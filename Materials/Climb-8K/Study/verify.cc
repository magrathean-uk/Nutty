#include "material.hpp"
#include <dispatch/dispatch.h>
#include <unistd.h>
#include <fstream>
#include <set>
constexpr int M=128,F=W/M;
struct Map {double a[M*M]={};};
struct Stats{
 double x=0,y=0,xx=0,yy=0,xy=0,n=0;
 void append(double v,double q){x+=v;y+=q;xx+=v*v;yy+=q*q;xy+=v*q;n++;}
 double r(){return (xy-x*y/n)/sqrt((xx-x*x/n)*(yy-y*y/n));}
};
Map layers[5][D];
void analyse(int c,string label){
 double best=-2;int t0=-1,t1=-1,sh=-1;
 for(int j=0;j<D;j++)for(int k=j+1;k<D;k++)for(int dx=0;dx<M;dx++){
  Stats s;
  for(int y=0;y<M;y++)for(int x=0;x<M;x++)s.append(layers[c][j].a[y*M+x],layers[c][k].a[y*M+((x+dx)&127)]);
  if(s.r()>best){best=s.r();t0=j+1;t1=k+1;sh=dx;}
 }
 printf("%s best shifted %.5f section %d vs %d shift %d, vertical",label.c_str(),best,t0,t1,sh);
 for(int delta=1;delta<D;delta++){
  Stats s;for(int j=0;j<D-delta;j++)for(int p=0;p<M*M;p++)s.append(layers[c][j].a[p],layers[c][j+delta].a[p]);
  printf(" %dm %.5f",delta*2,s.r());
 }
 puts("");
 if(c<2){
  set<array<int,256>> seen;int hits=0,total=0;
  for(int j=0;j<D;j++)for(int y=0;y<=M-16;y+=4)for(int x=0;x<M;x+=4){
   array<int,256> key{};int count=0;
   for(int q=0;q<256;q++){
    double u=layers[c][j].a[(y+q/16)*M+((x+q%16)&127)];
    key[q]=int(u*31+.5);count+=u>.5;
   }
   if(count<13 || count>243)continue;
   total++;hits+=!seen.insert(key).second;
  }
  printf("growth window %d eligible %d duplicate %d\n",c,total,hits);
 }
}
void down(Map& m,const U* d,int c){
 for(int yy=0;yy<M;yy++)for(int xx=0;xx<M;xx++){
  double sum=0;
  for(int y=yy*F;y<yy*F+F;y++)for(int x=xx*F;x<xx*F+F;x++){
   int i=y*W+x;
   double a=c==0?max(0,int(d[i]/257)-128)/127.:c==1?max(0,128-int(d[i]/257))/127.:c==3?d[i]/65535.:(int(d[3*i])*3+d[3*i+1]*6+d[3*i+2])/(65535.*10.);
   sum+=a;
  }
  m.a[yy*M+xx]=sum/(F*F);
 }
}
int main(){
 setvbuf(stdout,nullptr,_IOLBF,0);ifstream hash("incoming/fields/bakes.sha256");
 vector<U> prev[6];double maxn=0;
 double hiH[6]={},hiV[6]={},loH[6]={1e3,1e3,1e3,1e3,1e3,1e3},loV[6]={1e3,1e3,1e3,1e3,1e3,1e3};
 for(int t=0;t<D;t++){
  for(int r=0;r<=250;r++){
   ifstream log("matches.log");string line;int n=0;while(getline(log,line))n+=line=="encoded six maps";
   if(n>t)break;
   require(r<250,"waiting for files");sleep(1);
  }
  string dir="panels/"+tag(t)+"/"+tag(t)+"-";
  vector<U> maps[6];auto px=maps;
  for(int i=0;i<6;i+=2)dispatch_apply(2,dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^(size_t b){
   int c=b+i;
   px[c]=load16(dir+(c==5?"growth":names[c])+"-8K.png",W,W,c<2?3:1);
  });
  string cmd="/sbin/sha256sum > raw/test"+tag(t)+".txt";
  auto fp=popen(cmd.c_str(),"w");require(fp,"pipe");for(int c=0;c<5;c++)require(fwrite(maps[c].data(),sizeof(U),maps[c].size(),fp)==maps[c].size(),"pipe write");
  require(pclose(fp)==0,"checksum");
  string expected,name,actual;hash>>expected>>name;ifstream("raw/test"+tag(t)+".txt")>>actual;
  require(expected.size()==64&&expected==actual,"AIRR mismatched pixels");
  auto n=maps[1].data();
  for(int i=0;i<N;i++){
   double q=0;
   for(int k=0;k<3;k++){double u=n[3*i+k]/32767.5-1.;q+=u*u;}
   maxn=max(maxn,abs(sqrt(q)-1.));
  }
  for(int c=0;c<6;c++){
   int k=c<2?3:1;auto p=maps[c].data();double H=0,V=0,baseH=0,baseV=0;
   for(int r=0;r<W;r++){
    for(int ch=0;ch<k;ch++){
     H+=abs(int(p[r*W*k+ch])-p[(r*W+W-1)*k+ch]);
     if(t)V+=abs(int(p[(N-W+r)*k+ch])-prev[c][r*k+ch]);
     for(int n=0;n<64;n++){
      int u=n*128+62;
      baseH+=abs(int(p[(r*W+u)*k+ch])-p[(r*W+u+1)*k+ch]);
      baseV+=abs(int(p[(u*W+r)*k+ch])-p[((u+1)*W+r)*k+ch]);
     }
    }
   }
   double x=H*64/baseH;hiH[c]=max(hiH[c],x);loH[c]=min(loH[c],x);
   if(t){double y=V*64/baseV;hiV[c]=max(hiV[c],y);loV[c]=min(loV[c],y);}
   prev[c].assign(p,p+W*k);
  }
  for(int c=0;c<4;c++)down(layers[c][t],maps[c<2?5:c==2?0:2].data(),c);
  printf("master %d decoded all six maps, verified against AIRR\n",t+1);
 }
 printf("normal max error %.8f\n",maxn);require(maxn<.0002,"normal error");
 for(int c=0;c<6;c++)printf("%s X %.3f-%.3f Y %.3f-%.3f\n",c==5?"growth":names[c],loH[c],hiH[c],loV[c],hiV[c]);
 for(int i=0;i<2;i++){
  auto img=load16(string("Materials/Oak-8K/Oak-")+char('A'+i)+"-diff-8K.png",W,W,3);down(layers[4][i],img.data(),4);
 }
 for(int i=2;i<D;i++)layers[4][i]=layers[4][i%2];
 string label[5]={"moss","lichen","colour","height","old-A-B"};
 for(int i=0;i<5;i++)analyse(i,label[i]);
}
