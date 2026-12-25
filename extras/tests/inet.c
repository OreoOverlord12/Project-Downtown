// A pretend internet between pretend homes, with its own delay, jitter and loss for each home.
// inet <control file> <services netns> <router netns of home 0> <home 1> ...   home i has 5.5.(10+i).2, services answer at 5.5.x.1
// control file: one line per home "<delay ms one way> <jitter ms> <loss %>", read again whenever it changes
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sched.h>
#include <poll.h>
#include <time.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <net/if.h>
#include <linux/if_tun.h>
#define MAXH 17
typedef struct { double at; long no; int to,len; unsigned char d[1600]; } Pkt;
static Pkt*heap[262144]; static int hn=0; static long seq=0;
static double now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1000.0+t.tv_nsec/1e6;}
static int before(Pkt*a,Pkt*b){return a->at<b->at||(a->at==b->at&&a->no<b->no);}
static void push(Pkt*p){int i=hn++;while(i>0){int q=(i-1)/2;if(!before(p,heap[q]))break;heap[i]=heap[q];i=q;}heap[i]=p;}
static Pkt*pop(){Pkt*r=heap[0];Pkt*l=heap[--hn];int i=0;while(2*i+1<hn){int c=2*i+1;if(c+1<hn&&before(heap[c+1],heap[c]))c++;if(!before(heap[c],l))break;heap[i]=heap[c];i=c;}heap[i]=l;return r;}
static double rnd(){return rand()/(RAND_MAX+1.0);}
int main(int a,char**v){
  int n=a-2; int fd[MAXH]; double dl[MAXH]={0},ji[MAXH]={0},lo[MAXH]={0}; srand(time(0));
  for(int i=0;i<n;i++){char p[200];snprintf(p,200,"/var/run/netns/%s",v[2+i]);int f=open(p,O_RDONLY);if(f<0||setns(f,CLONE_NEWNET)){perror(p);return 1;}
    fd[i]=open("/dev/net/tun",O_RDWR|O_NONBLOCK);struct ifreq r={0};r.ifr_flags=IFF_TUN|IFF_NO_PI;strcpy(r.ifr_name,"w0");if(fd[i]<0||ioctl(fd[i],TUNSETIFF,&r)){perror("tun");return 1;}close(f);}
  puts("up");fflush(stdout); time_t seen=0; long seenn=0; double look=0;
  for(;;){
    double t=now();
    if(t>look){look=t+100;struct stat s;if(!stat(v[1],&s)&&(s.st_mtim.tv_sec!=seen||s.st_mtim.tv_nsec!=seenn)){seen=s.st_mtim.tv_sec;seenn=s.st_mtim.tv_nsec;FILE*f=fopen(v[1],"r");for(int i=1;i<n&&f;i++)if(fscanf(f,"%lf %lf %lf",&dl[i],&ji[i],&lo[i])!=3)break;if(f)fclose(f);}}
    while(hn&&heap[0]->at<=t){Pkt*p=pop();if(write(fd[p->to],p->d,p->len)<0){}free(p);}
    struct pollfd pf[MAXH];for(int i=0;i<n;i++){pf[i].fd=fd[i];pf[i].events=POLLIN;}
    double w=hn?heap[0]->at-now():20;if(w<0)w=0;if(w>20)w=20;struct timespec ts={0,(long)(w*1e6)};ppoll(pf,n,&ts,NULL);t=now();
    for(int i=0;i<n;i++)if(pf[i].revents&POLLIN)for(int k=0;k<200;k++){
      Pkt*p=malloc(sizeof(Pkt));p->len=read(fd[i],p->d,sizeof p->d);if(p->len<20){free(p);break;}
      unsigned char*d=p->d;int to=-1;if((d[0]>>4)==4&&d[16]==5&&d[17]==5)to=d[19]==1?0:(d[19]==2?d[18]-10+1:-1);
      if(to<0||to>=n||to==i){free(p);continue;}
      double keep=(1-lo[i]/100)*(1-lo[to]/100);if(rnd()>=keep){free(p);continue;}
      p->to=to;p->no=seq++;p->at=t+dl[i]+dl[to]+ji[i]*rnd()+ji[to]*rnd();push(p);}
  }}
