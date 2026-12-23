#include "plates.hpp"
#include <array>
int main(){
 constexpr int n=8192;
 std::ifstream logs("full/return/checks.txt");
 string line;std::getline(logs,line);demand(line.find("GPU NVIDIA GH200")==0,"expected GH200");
 std::cout<<"span_mm,sky_mean_percent,covered_from_right_16deg_percent,range_min,range_max\n";
 std::array<vector<u8>,2> rows;for(auto& a:rows)a.resize(n*17);
 vector<u8> previous(size_t(n)*n*17);
 for(int span:{27,36,45}){
  string stem="first-fork-"+std::to_string(span);
  std::ifstream f("full/masters/"+stem+".h16s",std::ios::binary);
  std::array<uint64_t,17> sums{};uint64_t covered=0;
  Plate sky(n,n,1),low(n,n,1);
  for(int y=0;y<n;y++){
   auto& row=rows[y%2];
   demand(bool(f.read(reinterpret_cast<char*>(row.data()),row.size())),"truncated field");
   for(int x=0;x<n;x++){
    auto current=&row[x*17];size_t i=size_t(y)*n+x;
    for(int k=0;k<=16;k++){
     if(span>27){
      auto v=previous[i*17+k];
      if((k<16?current[k]<v:current[k]>v))throw std::runtime_error("non-monotonic response");
     }
     sums[k]+=current[k];previous[i*17+k]=current[k];
    }
    sky.v[i]=current[16];low.v[i]=current[0];covered+=((int(current[0])*90)>16*255);
   }
  }
  string label;logs>>label;demand(stem==label,"missing stats");
  for(auto v:sums){uint64_t target;logs>>target;demand(logs.good()&&v==target,"full channel total");}
  auto bounds=std::minmax_element(sky.v.begin(),sky.v.end());
  std::cout<<std::fixed<<std::setprecision(4)<<span<<","<<sums[16]*100./(n*n*255.)<<","<<covered*100./(n*n)<<","<<int(*bounds.first)<<","<<int(*bounds.second)<<std::endl;
  sky.save(stem+"-sky-8K.png");low.save(stem+"-right-horizon-8K.png");
  demand(Plate::read(stem+"-sky-8K.png").v==sky.v&&Plate::read(stem+"-right-horizon-8K.png").v==low.v,"PNG mismatch");
 }
}
