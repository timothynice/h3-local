#include <net.h>
#include <gpu.h>
#include <command.h>
#include "h3ffn.h"
#include "ncnn/src/layer/vulkan/gemm_vulkan.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
#include <limits>
#include <fstream>
#include <memory>

int main(int argc, char** argv)
{
    if (argc != 4) { fprintf(stderr,"usage: stage-probe MODEL_PREFIX cpu|gpu|gpu-nosub OUTPUT_PREFIX\n"); return 2; }
    const bool gpu = std::string(argv[2]) != "cpu";
    const bool text = std::string(argv[1]).find("text-block") != std::string::npos;
    const bool dit = std::string(argv[1]).find("dit-block") != std::string::npos;
    if (gpu) ncnn::create_gpu_instance();
    {
        ncnn::Net net;
        net.opt.num_threads = 8;
        net.opt.use_vulkan_compute = gpu;
        net.opt.use_fp16_packed = false;
        net.opt.use_fp16_storage = false;
        net.opt.use_fp16_arithmetic = false;
        net.opt.use_bf16_packed = text || dit;
        net.opt.use_bf16_storage = text || dit;
        net.opt.use_winograd_convolution = false;
        net.opt.use_local_pool_allocator = false;
        net.opt.use_subgroup_ops = std::string(argv[2]) != "gpu-nosub";
        if (gpu) net.set_vulkan_device(0);
        if(std::string(argv[2]) == "gpu-paged") {
            net.opt.use_weights_in_disk = true;
            net.opt.weight_device_memory_limit = 1024ull*1024*1024;
            net.opt.weight_host_memory_limit = 128ull*1024*1024;
            if(const char* limit=std::getenv("H3_PROBE_DEVICE_MB"))net.opt.weight_device_memory_limit=std::strtoull(limit,0,10)*1024*1024;
            if(const char* limit=std::getenv("H3_PROBE_HOST_MB"))net.opt.weight_host_memory_limit=std::strtoull(limit,0,10)*1024*1024;
        }
        std::string prefix(argv[1]);
        h3::register_h3ffn(net);
        fprintf(stderr,"Loading VAE weights (%s)\n",argv[2]);
        if (net.load_param((prefix+".param").c_str()) || net.load_model((prefix+".bin").c_str())) return 3;
        fprintf(stderr,"MODEL LOADED\n");
        if(gpu && std::getenv("H3_PROBE_WEIGHTS_ONLY")) {
            for(const ncnn::Layer* layer:net.layers()) {
                if(layer->type!="Gemm")continue;
                const auto* gemm=static_cast<const ncnn::Gemm_vulkan*>(layer);
                const ncnn::VkMat& weight=gemm->B_data_gpu;
                const unsigned char* bytes=static_cast<const unsigned char*>(weight.mapped_ptr());
                const size_t size=weight.total()*weight.elemsize;
                uint64_t hash=14695981039346656037ull;
                if(bytes)for(size_t i=0;i<size;i++){hash^=bytes[i];hash*=1099511628211ull;}
                fprintf(stderr,"WEIGHT %s bytes=%zu type=%d hash=%016llx offset=%zu mapped=%d\n",layer->name.c_str(),size,weight.data?weight.data->storage_type:-1,(unsigned long long)hash,weight.buffer_offset(),bytes!=nullptr);
                if(layer->name=="s2_gemm_5")break;
            }
            return 0;
        }
        const int spatial = std::getenv("H3_PROBE_SPATIAL") ? std::atoi(std::getenv("H3_PROBE_SPATIAL")) : 1;
        const int rows = 7*spatial*spatial;
        ncnn::Mat input(24,rows), cosine(48,rows+5,1), sine(48,rows+5,1);
        for (int r=0;r<rows;r++) for(int c=0;c<24;c++) input.row(r)[c]=.1f*std::sin(r*.3f+c*.13f);
        for(int r=0;r<rows+5;r++) for(int j=0;j<48;j++) {
            const int axis=(j%24)/8, f=j%8;
            int t=r/(spatial*spatial),h=(r/spatial)%spatial,w=r%spatial;
            float pos = r<rows ? (axis==0 ? 2.f*((t+.5f)/7.f)-1.f : axis==1 ? 2.f*((h+.5f)/spatial)-1.f : 2.f*((w+.5f)/spatial)-1.f) : 0.f;
            float angle=6.283185307179586f*pos/std::pow(100.f,f/8.f);
            cosine.channel(0).row(r)[j]=std::cos(angle);
            sine.channel(0).row(r)[j]=std::sin(angle);
        }
        std::unique_ptr<ncnn::VkBlobAllocator> raw_blob;
        std::unique_ptr<ncnn::VkStagingAllocator> raw_staging;
        if(gpu) {raw_blob.reset(new ncnn::VkBlobAllocator(net.vulkan_device()));raw_staging.reset(new ncnn::VkStagingAllocator(net.vulkan_device()));}
        auto ex=net.create_extractor();
        if(gpu) {ex.set_blob_vkallocator(raw_blob.get());ex.set_workspace_vkallocator(raw_blob.get());ex.set_staging_vkallocator(raw_staging.get());}
        ex.set_light_mode(true);
        if(dit) {
            const char* saved = std::getenv("H3_REPLAY_PREFIX");
            if(!saved)return 8;
            for(const char* name:net.input_names()) {
                std::string base=std::string(saved)+"-"+name;
                std::ifstream shape(base+".shape");
                int dims,w,h,d,c,pack;size_t elemsize,total;
                if(!(shape>>dims>>w>>h>>d>>c>>elemsize>>pack>>total))return 9;
                ncnn::Mat m;
                if(dims==1)m.create(w,elemsize,pack);
                else if(dims==2)m.create(w,h,elemsize,pack);
                else if(dims==3)m.create(w,h,c,elemsize,pack);
                else if(dims==4)m.create(w,h,d,c,elemsize,pack);
                FILE* file=fopen((base+".bin").c_str(),"rb");
                if(!file || m.empty() || m.total()!=total)return 10;
                size_t read=fread(m.data,elemsize,total,file);fclose(file);
                if(read!=total)return 11;
                int result;
                if(gpu && (std::string(name)=="video" || std::string(name)=="audio")) {
                    ncnn::Option raw=net.opt;raw.use_bf16_packed=false;raw.use_bf16_storage=false;
                    raw.blob_vkallocator=raw_blob.get();raw.workspace_vkallocator=raw_blob.get();raw.staging_vkallocator=raw_staging.get();
                    ncnn::VkMat upload;ncnn::VkCompute cmd(net.vulkan_device());
                    cmd.record_upload(m,upload,raw);if(cmd.submit_and_wait())return 12;
                    result=ex.input(name,upload);
                } else result=ex.input(name,m);
                if(result)return 13;
            }
        } else if(text) {
            ncnn::Mat embedding(5120,8), poscos(64,8,1), possin(64,8,1), mask(8,8), zero(5120,8), bf;
            for(int r=0;r<8;r++)for(int c=0;c<5120;c++)embedding.row(r)[c]=.03f*std::sin(r*.3f+c*.13f);
            ncnn::cast_float32_to_bfloat16(embedding,bf);
            for(int r=0;r<8;r++) {
                for(int c=0;c<8;c++) mask.row(r)[c]=c>r ? -std::numeric_limits<float>::infinity():0.f;
                for(int c=0;c<64;c++) {float a=r/std::pow(5000000.f,2.f*c/128.f);poscos.channel(0).row(r)[c]=std::cos(a);possin.channel(0).row(r)[c]=std::sin(a);}
            }
            zero.fill(0.f);
            if(ex.input("embeddings",bf)||ex.input("cos",poscos)||ex.input("sin",possin)||ex.input("mask",mask)||ex.input("deepstack0",zero)||ex.input("deepstack1",zero)||ex.input("deepstack2",zero))return 4;
        } else if(ex.input("in0",input)||ex.input("in1",cosine)||ex.input("in2",sine))return 4;
        std::vector<const char*> blobs = dit ?
            std::vector<const char*>{"video_features","audio_features","text_features","refined_text","hidden_0","s6_18","s6_41","s6_46","s6_52","s6_58","hidden_1"} : text ?
            std::vector<const char*>{"text0_10","text0_qkv_flat","text0_25","text0_27","text0_30","text0_41","block_00"} :
            std::vector<const char*>{"s0_4","projected","s2_11","s2_49","decoded","out0"};
        if(std::getenv("H3_PROBE_OUTPUT_ONLY"))blobs={"out0"};
        if(const char* blob=std::getenv("H3_PROBE_BLOB"))blobs={blob};
        for(const char* name:blobs) {
            ncnn::Mat value,plain;
            if(ex.extract(name,value)) {fprintf(stderr,"EXTRACT FAILED %s\n",name);return 5;}
            ncnn::convert_packing(value,plain,1);
            if((text||dit) && plain.elembits()==16) {ncnn::Mat fp32;ncnn::cast_bfloat16_to_float32(plain,fp32);plain=fp32;}
            if(plain.elemsize!=4u) {fprintf(stderr,"Not FP32: %s\n",name);return 6;}
            const float* p=plain;
            size_t count=plain.total(); double sum=0,sq=0;size_t nonfinite=0;
            for(size_t i=0;i<count;i++){ if(!std::isfinite(p[i]))nonfinite++;else{sum+=p[i];sq+=p[i]*p[i];} }
            fprintf(stderr,"BLOB %s shape=%d,%d,%d,%d count=%zu mean=%g rms=%g nonfinite=%zu\n",name,plain.w,plain.h,plain.d,plain.c,count,sum/count,std::sqrt(sq/count),nonfinite);
            FILE* file=fopen((std::string(argv[3])+"-"+name+".f32").c_str(),"wb");
            if(!file)return 7;
            // All probe outputs are flat or 2-D; no padded channel rows.
            fwrite(p,sizeof(float),count,file);fclose(file);
        }
    }
    if(gpu)ncnn::destroy_gpu_instance();
    return 0;
}
