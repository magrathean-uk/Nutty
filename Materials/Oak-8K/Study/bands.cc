#include "pbr.hpp"
#include <numeric>
constexpr int W=8192;
int main(int argc,char** argv){
 auto p=load16(argv[1],8192,8192,3);
 auto s=load16("Assets/Oak/jolcham_oak_bark_01_diff_4k.png",4096,8192,3);
 int ix=700;
 for(int y:{0,85,164,200,284,385,511,602,603,604,605,951,2300,2430,2459,2460}){
  printf("y%d result %d top %d middle %d next %d\n",y,p[(8192*y+ix)*3],s[((4095&(ix+1773))+4096*(8191&(y+7503)))*3],s[((4095&(ix+2407))+4096*(8191&(y+4725)))*3],s[((4095&(ix+2457))+4096*(8191&(y+3696)))*3]);
 }
 vector<pair<double,int>> rows,cols;
 vector<double> sums(W);
 for(int y=0;y<W;y++){
  double sum=0;
  for(int x=0;x<W;x++)for(int i=0;i<3;i++){
   int a=3*(y*W+x)+i;
   sum+=abs(int(p[a])-p[(a-3*W+3*W*W)%(3*W*W)]);
   sums[x]+=abs(int(p[a])-p[x?a-3:a+3*(W-1)]);
  }
  rows.push_back({sum/(3*W*65535.),y});
 }
 for(int x=0;x<W;x++)cols.push_back({sums[x]/(3*W*65535.),x});
 for(auto l:{rows,cols}){
  sort(l.rbegin(),l.rend());for(int i=0;i<8;i++)printf("%d=%.4f ",l[i].second,l[i].first);printf("median=%.4f\n",l[4096].first);
 }
}
