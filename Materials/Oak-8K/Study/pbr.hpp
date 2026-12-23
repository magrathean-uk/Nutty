#pragma once
#include <png.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <cstdlib>
#include <vector>
#include <array>
#include <string>
#include <algorithm>
#include <cstring>
#include <stdexcept>
using namespace std;
using U=uint16_t;
const char* names[]={"diff","nor_gl","disp","ao","rough"};
inline void require(bool x,const char* msg){if(!x)throw runtime_error(msg);}
vector<U> load16(string p,int w,int h,int c){
 auto f=fopen(p.c_str(),"rb");require(f!=nullptr,p.c_str());
 auto a=png_create_read_struct(PNG_LIBPNG_VER_STRING,nullptr,nullptr,nullptr);
 auto info=png_create_info_struct(a); if(setjmp(png_jmpbuf(a)))abort();
 png_init_io(a,f);png_read_info(a,info);
 require((int)png_get_image_width(a,info)==w && (int)png_get_image_height(a,info)==h &&
 png_get_channels(a,info)==c && png_get_bit_depth(a,info)==16,"unexpected png");
 png_set_swap(a);png_read_update_info(a,info);
 vector<U> out((size_t)w*h*c);
 for(int j=0;j<h;j++)png_read_row(a,(png_bytep)(out.data()+j*w*c),nullptr);
 png_read_end(a,info);png_destroy_read_struct(&a,&info,nullptr);fclose(f);return out;
}
void save16(string p,const U* src,int w,int h,int c,bool colour){
 auto f=fopen(p.c_str(),"wb");require(f!=nullptr,p.c_str());
 auto a=png_create_write_struct(PNG_LIBPNG_VER_STRING,nullptr,nullptr,nullptr);
 auto info=png_create_info_struct(a); if(setjmp(png_jmpbuf(a)))abort();
 png_init_io(a,f); png_set_compression_level(a,2);
 png_set_IHDR(a,info,w,h,16,c==3?PNG_COLOR_TYPE_RGB:PNG_COLOR_TYPE_GRAY,PNG_INTERLACE_NONE,PNG_COMPRESSION_TYPE_BASE,PNG_FILTER_TYPE_BASE);
 if(colour) png_set_sRGB(a,info,PNG_sRGB_INTENT_PERCEPTUAL);
 png_write_info(a,info);png_set_swap(a);
 for(int j=0;j<h;j++)png_write_row(a,(png_bytep)(src+j*w*c));
 png_write_end(a,info);png_destroy_write_struct(&a,&info);require(!fclose(f),"write");
}

