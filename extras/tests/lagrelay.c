// UDP relay that adds delay, jitter, loss, and optional freezes. One upstream socket per client.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <poll.h>
#include <time.h>
#include <arpa/inet.h>
#include <sys/socket.h>
#define MAXC 32
#define MAXQ 65536
typedef struct { double at; int dir, c, len; unsigned char d[2048]; } Pkt;
static Pkt *heap[MAXQ]; static int hn=0;
static double now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1000.0+t.tv_nsec/1e6;}
static void push(Pkt*p){int i=hn++;while(i>0){int q=(i-1)/2;if(heap[q]->at<=p->at)break;heap[i]=heap[q];i=q;}heap[i]=p;}
static Pkt*pop(){Pkt*r=heap[0];Pkt*l=heap[--hn];int i=0;while(2*i+1<hn){int c=2*i+1;if(c+1<hn&&heap[c+1]->at<heap[c]->at)c++;if(l->at<=heap[c]->at)break;heap[i]=heap[c];i=c;}heap[i]=l;return r;}
int main(int a,char**v){
  int lp=atoi(v[1]);double delay=atof(v[4]),jit=atof(v[5]),loss=atof(v[6])/100.0;srand(a>7?atoi(v[7]):1);
  double freeze_every=a>8?atof(v[8]):0, freeze_len=a>9?atof(v[9]):0;
  int ls=socket(AF_INET,SOCK_DGRAM,0);struct sockaddr_in la={0};la.sin_family=AF_INET;la.sin_port=htons(lp);la.sin_addr.s_addr=htonl(INADDR_ANY);
  if(bind(ls,(void*)&la,sizeof la)){perror("bind");return 1;}
  struct sockaddr_in ta={0};ta.sin_family=AF_INET;ta.sin_port=htons(atoi(v[3]));inet_pton(AF_INET,v[2],&ta.sin_addr);
  struct sockaddr_in ca[MAXC];int cs[MAXC];double last[MAXC][2];int nc=0;double t0=now();long n[2]={0},b[2]={0},lost=0;double rep=t0;
  double walk[2]={0,0};
  for(;;){
    struct pollfd pf[MAXC+1];pf[0].fd=ls;pf[0].events=POLLIN;for(int i=0;i<nc;i++){pf[i+1].fd=cs[i];pf[i+1].events=POLLIN;}
    int to=hn?(int)(heap[0]->at-now()):50;if(to<0)to=0;if(to>50)to=50;
    struct timespec ts={0,0};double w=hn?heap[0]->at-now():50;if(w<0)w=0;if(w>50)w=50;ts.tv_nsec=(long)(w*1e6);
    ppoll(pf,nc+1,&ts,NULL);
    double t=now();
    for(int s=0;s<=nc;s++){ if(!(pf[s].revents&POLLIN))continue;
      for(;;){Pkt*p=malloc(sizeof(Pkt));struct sockaddr_in f;socklen_t fl=sizeof f;
        p->len=recvfrom(pf[s].fd,p->d,sizeof p->d,MSG_DONTWAIT,(void*)&f,&fl);
        if(p->len<0){free(p);break;}
        if(s==0){int c=-1;for(int i=0;i<nc;i++)if(ca[i].sin_port==f.sin_port&&ca[i].sin_addr.s_addr==f.sin_addr.s_addr)c=i;
          if(c<0){if(nc>=MAXC){free(p);continue;}c=nc++;ca[c]=f;cs[c]=socket(AF_INET,SOCK_DGRAM,0);connect(cs[c],(void*)&ta,sizeof ta);last[c][0]=last[c][1]=0;}
          p->dir=0;p->c=c;}
        else{p->dir=1;p->c=s-1;}
        n[p->dir]++;b[p->dir]+=p->len+28;
        if((double)rand()/RAND_MAX<loss){lost++;free(p);continue;}
        double r=(double)rand()/RAND_MAX;
        double x=t+delay+jit*r*r; if(rand()%200==0)x+=jit*2; // occasional spike
        if(freeze_every>0){double ph=(t-t0)/1000.0;double k=ph-freeze_every*(int)(ph/freeze_every);if(ph>freeze_every&&k<freeze_len/1000.0)x+=freeze_len-k*1000.0;}
        if(x<last[p->c][p->dir])x=last[p->c][p->dir];last[p->c][p->dir]=x;p->at=x;
        if(hn<MAXQ-1)push(p);else free(p);
      }}
    t=now();
    while(hn&&heap[0]->at<=t){Pkt*p=pop();if(p->dir==0)send(cs[p->c],p->d,p->len,0);else sendto(ls,p->d,p->len,0,(void*)&ca[p->c],sizeof ca[0]);free(p);}
    if(t-rep>20000){fprintf(stderr,"[relay %d] up %ld pkt %.1f kbit/s, down %ld pkt %.1f kbit/s, lost %ld\n",lp,n[0],b[0]*8.0/(t-rep),n[1],b[1]*8.0/(t-rep),lost);rep=t;n[0]=n[1]=b[0]=b[1]=lost=0;}
  }}
