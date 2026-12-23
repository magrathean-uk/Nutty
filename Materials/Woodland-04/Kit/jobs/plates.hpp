#pragma once
// Offline plate IO. Decode 8/16-bit source channels without colour transformations.
#include <png.h>
#include <cstdint>
#include <cstdio>
#include <cmath>
#include <vector>
#include <stdexcept>
#include <algorithm>
#include <string>
#include <fstream>
#include <iostream>
#include <sstream>
#include <iomanip>
#include <array>
#include <set>
#include <map>
#include <cstring>
#include <limits>
#include <cstdlib>
#include <sys/stat.h>
using u8 = uint8_t;
using u16 = uint16_t;
using u32 = uint32_t;
using Bytes = std::vector<u8>;
using std::size_t;
using std::string;
using std::vector;
inline void demand(bool b,const string& err){if(!b) throw std::runtime_error(err);}
inline std::string number(int n) {std::ostringstream s;s<<std::setw(3)<<std::setfill('0')<<n;return s.str();}
inline void folder(const string& n) { demand(mkdir(n.c_str(),0700)==0,"Cannot create fresh folder "+n); }
struct Plate {
    int w=0,h=0,ch=0,bits=0;
    Bytes v;
    Plate()=default;
    Plate(int width,int height,int channels,int depth=8):w(width),h(height),ch(channels),bits(depth),v(size_t(w)*h*ch*(bits/8)){}
    u16 scalar(size_t i)const {return u16((unsigned(v[2*i])<<8)|v[2*i+1]);}
    void put(size_t i,u16 a) {v[2*i]=u8(a>>8);v[2*i+1]=u8(a);}
    size_t step()const {return size_t(w)*ch*(bits/8);}
    void save(const string& name) const {
        FILE* f=std::fopen(name.c_str(),"wb");demand(bool(f),"open "+name);
        png_structp p=png_create_write_struct(PNG_LIBPNG_VER_STRING,nullptr,nullptr,nullptr);
        demand(p!=nullptr,"writer");
        png_infop info=png_create_info_struct(p);demand(info!=nullptr,"image metadata");
        if(setjmp(png_jmpbuf(p))) {png_destroy_write_struct(&p,&info);fclose(f);throw std::runtime_error("write "+name);}
        png_init_io(p,f);
        int mode=ch==4?PNG_COLOR_TYPE_RGBA:ch==3?PNG_COLOR_TYPE_RGB:PNG_COLOR_TYPE_GRAY;
        png_set_IHDR(p,info,w,h,bits,mode,PNG_INTERLACE_NONE,PNG_COMPRESSION_TYPE_DEFAULT,PNG_FILTER_TYPE_DEFAULT);
        png_set_compression_level(p,1);
        png_set_filter(p,0,PNG_FILTER_SUB);
        png_write_info(p,info);
        for(int i=0;i<h;i++)png_write_row(p,const_cast<png_bytep>(v.data()+i*step()));
        png_write_end(p,info);png_destroy_write_struct(&p,&info);
        demand(std::fclose(f)==0,"close "+name);
    }
    static Plate read(const string& name) {
        Plate r;
        FILE* f=std::fopen(name.c_str(),"rb");demand(f!=nullptr,"open "+name);
        png_structp p=png_create_read_struct(PNG_LIBPNG_VER_STRING,nullptr,nullptr,nullptr);
        demand(p!=nullptr,"reader");png_infop info=png_create_info_struct(p);demand(info!=nullptr,"info");
        if(setjmp(png_jmpbuf(p))){png_destroy_read_struct(&p,&info,nullptr);fclose(f);throw std::runtime_error("read "+name);}
        png_init_io(p,f);png_read_info(p,info);
        r.w=int(png_get_image_width(p,info));r.h=int(png_get_image_height(p,info));
        demand(r.w>0&&r.w<=16384&&r.h>0&&r.h<=16384,"unexpected image size");
        demand(png_get_interlace_type(p,info)==PNG_INTERLACE_NONE,"interlaced source");
        if(png_get_color_type(p,info)==PNG_COLOR_TYPE_PALETTE)png_set_palette_to_rgb(p);
        if(png_get_color_type(p,info)==PNG_COLOR_TYPE_GRAY && png_get_bit_depth(p,info)<8)png_set_expand_gray_1_2_4_to_8(p);
        png_read_update_info(p,info);
        r.ch=png_get_channels(p,info);r.bits=png_get_bit_depth(p,info);
        demand((r.bits==8||r.bits==16)&&r.step()==png_get_rowbytes(p,info),"row format");
        r.v.resize(r.step()*r.h);
        for(int y=0;y<r.h;y++)png_read_row(p,r.v.data()+r.step()*y,nullptr);
        png_read_end(p,info);png_destroy_read_struct(&p,&info,nullptr);fclose(f);return r;
    }
};
struct Field {
    u16 h;
    u8 r,g,b,a,rough,tag;
};
static_assert(sizeof(Field)==8);
struct Box {int x=0,y=0,w=0,h=0,base=0;};
struct Source {
    vector<Field> data;
    int w=0,h=0;
    Box boxes[8]{};
    void load(const string& prefix,bool leaf) {
        w=8192; h=leaf?8192:16384;int n=w*h;
        data.resize(n);
        auto read=[&](string suffix){
            auto im=Plate::read(prefix+"-"+suffix+".png");
            demand(im.w==w&&im.h==h,"source dimension");
            return im;
        };
        {
            auto im=read(leaf?"Color":"diff");int d=im.bits/8;
            demand(im.ch>=3,"source colour");
            for(int i=0;i<n;i++){
                auto* rgb=im.v.data()+size_t(i)*im.ch*d;
                auto& t=data[i]; t.r=rgb[0];t.g=rgb[d];t.b=rgb[2*d]; t.a=im.ch==4?rgb[3*d]:255;
                t.tag=0;
            }
        }
        {
            auto im=read(leaf?"Displacement":"disp");
            demand(im.ch==1&&im.bits==16,"source height");
            for(int i=0;i<n;i++)data[i].h=im.scalar(i);
        }
        for(int c=0;c<(leaf?2:1);c++){
            auto im=read(c?"Opacity":(leaf?"Roughness":"rough"));int d=im.bits/8;
            for(int i=0;i<n;i++){
                auto v=im.v[size_t(i)*im.ch*d];
                if(im.ch==3)demand(v==im.v[size_t(i)*im.ch*d+d]&&v==im.v[size_t(i)*im.ch*d+2*d],"non-grey index");
                if(c)data[i].a=v;else data[i].rough=v;
            }
        }
    }
    void label(bool old) {
        int nx=old?2:3,ny=old?4:2;
        // Keep the largest connected component per specimen, preserving actual internal holes.
        vector<int> q,best;q.reserve(4000000);best.reserve(4000000);
        for(int cell=0;cell<nx*ny;++cell){
            int u0=(cell%nx)*w/nx, u1=(cell%nx+1)*w/nx;
            // The upper right blade crosses the exact two-thirds split.
            if(!old && cell%nx==1)u1=5296;
            if(!old && cell%nx==2)u0=5296;
            int v0=(cell/nx)*h/ny, v1=(cell/nx+1)*h/ny;
            best.clear();
            for(int y=v0;y<v1;y++)for(int x=u0;x<u1;x++){
                int i=y*w+x;if(data[i].a<96||data[i].tag)continue;
                q.clear();q.push_back(i);data[i].tag=255;
                for(size_t j=0;j<q.size();j++){
                    int ix=q[j]%w,iy=q[j]/w;
                    for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){
                        if(ix+dx<u0||ix+dx>=u1||iy+dy<v0||iy+dy>=v1)continue;
                        int z=q[j]+dy*w+dx;
                        if(data[z].tag==0&&data[z].a>=96){data[z].tag=255;q.push_back(z);}
                    }
                }
                if(q.size()>best.size())q.swap(best);
            }
            demand(best.size()>100000,"missing specimen");
            int xmin=w,xmax=-1,ymin=h,ymax=-1;
            for(int i:best) {
                int x=i%w,y=i/w;
                xmin=std::min(xmin,x);xmax=std::max(xmax,x);
                ymin=std::min(ymin,y);ymax=std::max(ymax,y);
                data[i].tag=u8(cell+1);
            }
            // Retain partially covered edge pixels and exclude dust and neighbouring blades.
            for(int i:best)for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){
                int j=i+dx+w*dy;
                if(j>=0&&j<w*h&&data[j].tag==0&&data[j].a>0)data[j].tag=u8(cell+1);
            }
            demand(xmin>u0+3&&ymin>v0+3&&xmax<u1-4&&ymax<v1-4,"source crop cut an edge");
            int base=0,count=0;
            for(int i:best){
                if(old?i%w>=xmax-3:i/w>=ymax-3) {base+=old?i/w:i%w;count++;}
            }
            demand(count>0,"lost base");base/=count;
            boxes[cell]={xmin,ymin,xmax-xmin+1,ymax-ymin+1,base};
            std::cout<<(old?"dry":"green")<<" "<<cell<<" bounds "<<xmin<<" "<<ymin<<" "<<xmax<<" "<<ymax<<" base "<<base<<" count "<<best.size()<<"\n";
        }
        std::cout.flush();
    }
};
