// Compare each game render against an integer-scale render of the same
// camera sample. Report errors in sRGB bytes after linear-light averaging.
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <string>
#include <vector>
#include <png.h>

namespace {
using Bytes = std::vector<unsigned char>;
struct Image {
    int w,h;
    Bytes rgb;
    explicit Image(const std::string& path) {
        png_image p{};
        p.version=PNG_IMAGE_VERSION;
        if(!png_image_begin_read_from_file(&p,path.c_str())) { std::fprintf(stderr,"%s\n",path.c_str()); std::exit(1); }
        p.format=PNG_FORMAT_RGBA;
        w=p.width; h=p.height;
        rgb.resize(PNG_IMAGE_SIZE(p));
        if(!png_image_finish_read(&p,nullptr,rgb.data(),0,nullptr)) std::exit(2);
        png_image_free(&p);
        for(size_t k=3;k<rgb.size();k+=4) if(rgb[k]!=255) {std::fprintf(stderr,"Non-opaque output\n");std::exit(3);}
    }
};
struct Errors {
    unsigned long long n=0;
    double absolute=0,squares=0;
    std::vector<size_t> counts=std::vector<size_t>(256);
    void insert(double d) {
        ++n;
        absolute+=d;
        squares+=d*d;
        counts.at((int)std::round(d))++;
    }
    size_t percentile(double p) const {
        size_t seen=0;
        for(size_t i=0;i<counts.size();i++){
            seen+=counts[i];
            if(seen>=n*p)return i;
        }
        return 255;
    }
    void print(const std::string& label,const char* area) const {
        std::printf("%s,%s,%llu,%.5f,%.5f,%zu,%zu\n",label.c_str(),area,n,absolute/n,
                    std::sqrt(squares/n),percentile(.95),percentile(.99));
    }
};
double linear[256];
double srgb(double x){return 255.*(x<=.0031308 ? 12.92*x : 1.055*std::pow(x,1./2.4)-.055);}
}
int main(int argc,char**argv) {
    if(argc<4) {std::fprintf(stderr,"Usage: compare reference.png label camera1.png [camera2.png ...]\n");return 1;}
    for(int i=0;i<256;i++){
        double c=i/255.;
        linear[i]=c<=.04045 ? c/12.92 : std::pow((c+.055)/1.055,2.4);
    }
    Image ref(argv[1]);
    for(int a=3;a<argc;a++) {
        Image img(argv[a]);
        int factor=ref.w/img.w;
        if(factor<2 || ref.w!=img.w*factor || ref.h!=img.h*factor) return 4;
        Errors all,top,middle,left,right;
        for(int y=0;y<img.h;y++)for(int x=0;x<img.w;x++) {
            double u=(x+.5)/img.w, v=(y+.5)/img.h;
            double values[3]={};
            for(int row=0;row<factor;row++) for(int col=0;col<factor;col++) {
                auto p=ref.rgb.data()+4*((y*factor+row)*ref.w+x*factor+col);
                for(int j=0;j<3;j++) values[j]+=linear[p[j]];
            }
            for(int j=0;j<3;j++) {
                double reference=srgb(values[j]/(factor*factor));
                double d=std::abs(reference-img.rgb[4*(y*img.w+x)+j]);
                all.insert(d);
                if(v<.28) top.insert(d);
                if(v>.32 && v<.63 && u>.18 && u<.82) middle.insert(d);
                if(v>.64 && u<.36) left.insert(d);
                if(v>.64 && u>.64) right.insert(d);
            }
        }
        auto name=std::string(argv[a]);
        auto slash=name.find_last_of('/');
        if(slash!=std::string::npos) {
            name=name.substr(0,slash);
            name=name.substr(name.find_last_of('/')+1);
        }
        auto label=std::string(argv[2])+","+name;
        all.print(label,"all");top.print(label,"top");middle.print(label,"wood");
        left.print(label,"lower_left");right.print(label,"lower_right");
    }
}
