#include "pbr.hpp"
#include <numeric>
#include <future>
#include <array>
constexpr int W=8192,H=8192;
struct Measures{
 double sum=0,square=0;int n=0;array<int,4096> hist{};
 void add(double d){
  sum+=d;square+=d*d;n++;hist[min(4095,int(d*4096.))]++;
 }
 double avg()const{return sum/n;}
 double p95()const{int n0=0;for(int i=0;i<4096;i++){n0+=hist[i];if(n0>=n*.95)return double(i)/4096.;}return 1.;}
};
void test(int c){
 int k=c<2?3:1;
 string suffix=string("-")+names[c]+"-8K.png";
 auto a=load16("Oak-A"+suffix,W,H,k);
 auto b=load16("Oak-B"+suffix,W,H,k);
 int same=0;for(int i=0;i<H;i++)if(memcmp(a.data()+i*W*k,b.data()+i*W*k,W*k*sizeof(U))==0)same++;
 require(memcmp(a.data(),b.data(),W*k*sizeof(U))==0&&memcmp(a.data()+(H-1)*W*k,b.data()+(H-1)*W*k,W*k*sizeof(U))==0,"incompatible boundaries");
 for(int j=0;j<2;j++){
  const auto &pix=j?b:a;
  auto diff=[&](int u,int v){double d=0;for(int z=0;z<k;z++)d+=abs(int(pix[u*k+z])-int(pix[v*k+z]));return d/(65535.*k);};
  Measures sx,sy,ix,iy;
  vector<double> row(W),col(W);long long equalCount=0;double xx=0,xy=0,x=0,yy=0,y=0;
  double maxerror=0;long points=0;
  for(int n=0;n<W;n++){
   sx.add(diff(n*W,n*W+W-1));sy.add(diff(n,n+W*(H-1)));
   for(int m=13;m<W-1;m+=67){
    ix.add(diff(n*W+m,n*W+m+1));iy.add(diff(m*W+n,m*W+n+W));
   }
  }
  for(int i=0;i<W*H;i+=1){
   int ry=i/W,xxp=i%W;
   row[ry]+=diff(i,ry?i-W:i+W*(W-1))/W;
   col[xxp]+=diff(i,xxp?i-1:i+W-1)/W;
   if(c==1){
    double length=0;for(int z=0;z<3;z++){double u=pix[3*i+z]/32767.5-1.;length+=u*u;}
    maxerror=max(maxerror,abs(sqrt(length)-1.));
   }
   if((i%W)>=W/2) continue;
   auto V=[&](int idx){return (c==0?.2126*pix[idx*k]+.7152*pix[idx*k+1]+.0722*pix[idx*k+2]:pix[idx*k])/65535.;};
   double p=V(i),q=V(i+W/2);
   xx+=p*p;xy+=p*q;yy+=q*q;x+=p;y+=q;points++;
   equalCount+=(diff(i,i+W/2)==0.);
  }
  double r=(xy-x*y/points)/sqrt((xx-x*x/points)*(yy-y*y/points));
  require(std::isfinite(r) && maxerror<0.0001,"invalid correlation or vector");
  printf("%c %-6s x95=%.5f/%.5f xMean=%.5f/%.5f y95=%.5f/%.5f yMean=%.5f/%.5f halfR=%.4f halfExact=%.7f equalRows=%d maxNormErr=%.6f\n",'A'+j,names[c],sx.p95(),ix.p95(),sx.avg(),ix.avg(),sy.p95(),iy.p95(),sy.avg(),iy.avg(),r,double(equalCount)/points,same,maxerror);
  int rmax=max_element(row.begin(),row.end())-row.begin(),cmax=max_element(col.begin(),col.end())-col.begin();
  double peakr=row[rmax],peakc=col[cmax]; sort(row.begin(),row.end());sort(col.begin(),col.end());
  printf("peakY=%d %.5f median %.5f ratio %.3f peakX=%d %.5f median %.5f ratio %.3f\n",rmax,peakr,row[4096],peakr/row[4096],cmax,peakc,col[4096],peakc/col[4096]);
 }
}
int main(){for(int c=0;c<5;c++)test(c);}


