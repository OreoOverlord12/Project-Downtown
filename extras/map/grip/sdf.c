/* sdf in out : signed distance to a pile of closed shapes on a grid (negative = inside one of them), for grips.py
   in: int32 triangles,nx,ny,nz; float32 ox,oy,oz,step; triangles*9 float32.   gcc -O3 -march=native -ffast-math -fopenmp sdf.c -o sdf -lm */
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
typedef float f;
static int n,X,Y,Z; static f o[3],h; static f *T;
static inline f dist2(const f*p,const f*t){
  f ab[3],ac[3],ap[3]; for(int i=0;i<3;i++){ab[i]=t[3+i]-t[i];ac[i]=t[6+i]-t[i];ap[i]=p[i]-t[i];}
#define D(a,b) (a[0]*b[0]+a[1]*b[1]+a[2]*b[2])
  f d1=D(ab,ap),d2=D(ac,ap); f aa=D(ab,ab),cc=D(ac,ac),ac_=D(ab,ac); f v,w;
  f bp[3],cp[3]; for(int i=0;i<3;i++){bp[i]=p[i]-t[3+i];cp[i]=p[i]-t[6+i];}
  f d3=D(ab,bp),d4=D(ac,bp),d5=D(ab,cp),d6=D(ac,cp); f vc=d1*d4-d3*d2,vb=d5*d2-d1*d6,va=d3*d6-d5*d4;
  if(d1<=0&&d2<=0){v=0;w=0;} else if(d3>=0&&d4<=d3){v=1;w=0;} else if(vc<=0&&d1>=0&&d3<=0){v=d1/(d1-d3);w=0;} else if(d6>=0&&d5<=d6){v=0;w=1;}
  else if(vb<=0&&d2>=0&&d6<=0){v=0;w=d2/(d2-d6);} else if(va<=0&&(d4-d3)>=0&&(d5-d6)>=0){w=(d4-d3)/((d4-d3)+(d5-d6));v=1-w;} else {f k=1.f/(va+vb+vc);v=vb*k;w=vc*k;}
  f s=0; for(int i=0;i<3;i++){f q=ap[i]-ab[i]*v-ac[i]*w;s+=q*q;} return s; }
static double turns(const f*p){ double s=0; for(int k=0;k<n;k++){const f*t=T+9*k; double a[3],b[3],c[3]; for(int i=0;i<3;i++){a[i]=t[i]-p[i];b[i]=t[3+i]-p[i];c[i]=t[6+i]-p[i];}
  double A=sqrt(D(a,a)),B=sqrt(D(b,b)),C=sqrt(D(c,c)); double det=a[0]*(b[1]*c[2]-b[2]*c[1])-a[1]*(b[0]*c[2]-b[2]*c[0])+a[2]*(b[0]*c[1]-b[1]*c[0]); s+=atan2(det,A*B*C+D(a,b)*C+D(b,c)*A+D(c,a)*B);} return s*2/(4*M_PI); }
int main(int c,char**v){ FILE*F=fopen(v[1],"rb"); int hd[4]; if(fread(hd,4,4,F)!=4)return 1; n=hd[0];X=hd[1];Y=hd[2];Z=hd[3]; f q[4]; if(fread(q,4,4,F)!=4)return 1; memcpy(o,q,12); h=q[3]; T=malloc(36L*n); if(fread(T,36,n,F)!=(size_t)n)return 1; fclose(F);
  long N=(long)X*Y*Z; f*d=malloc(4*N); signed char*s=calloc(N,1);
#pragma omp parallel for schedule(dynamic,2)
  for(int z=0;z<Z;z++)for(int y=0;y<Y;y++)for(int x=0;x<X;x++){ f p[3]={o[0]+x*h,o[1]+y*h,o[2]+z*h}; f b=1e9f; for(int k=0;k<n;k++){f e=dist2(p,T+9*k); if(e<b)b=e;} d[((long)z*Y+y)*X+x]=sqrtf(b); }
  /* which side: once for every region that is clear of the surface, and one by one close to it */
  long*st=malloc(8*N); f far=h*1.8f;
  for(long i=0;i<N;i++) if(!s[i]&&d[i]>far){ long x=i%X,y=(i/X)%Y,z=i/X/Y; f p[3]={o[0]+x*h,o[1]+y*h,o[2]+z*h}; signed char g=fabs(turns(p))>.5?-1:1; long m=0; st[m++]=i; s[i]=g; while(m){ long j=st[--m]; long a=j%X,b=(j/X)%Y,e=j/X/Y; long nb[6]={a>0?j-1:-1,a<X-1?j+1:-1,b>0?j-X:-1,b<Y-1?j+X:-1,e>0?j-(long)X*Y:-1,e<Z-1?j+(long)X*Y:-1}; for(int k=0;k<6;k++) if(nb[k]>=0&&!s[nb[k]]&&d[nb[k]]>far){s[nb[k]]=g;st[m++]=nb[k];} } }
#pragma omp parallel for schedule(dynamic,256)
  for(long i=0;i<N;i++) if(!s[i]){ long x=i%X,y=(i/X)%Y,z=i/X/Y; f p[3]={o[0]+x*h,o[1]+y*h,o[2]+z*h}; s[i]=fabs(turns(p))>.5?-1:1; }
  for(long i=0;i<N;i++) d[i]*=s[i];
  F=fopen(v[2],"wb"); fwrite(d,4,N,F); fclose(F); return 0; }
