// winswap MODE COUNT: a small visible window with a D3D11 swapchain. present, resize (ResizeBuffers each time), child (a new child window and swapchain each time), hide
#include <d3d11.h>
#include <dxgi1_2.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
static ID3D11Device*d; static ID3D11DeviceContext*c; static IDXGIFactory*f; static const GUID T2D={0x6f15aaf2,0xd208,0x4e89,{0x9a,0xb4,0x48,0x95,0x35,0xd3,0x4f,0x9c}},DD={0x54ec77fa,0x1377,0x44e6,{0x8c,0x32,0x88,0xfd,0x5f,0x44,0xc8,0x4c}},FF={0x7b7166ec,0x21c7,0x44ae,{0xb2,0x1a,0xc9,0xae,0x32,0x1a,0xe3,0x69}};
static void pump(int ms){ DWORD t=GetTickCount()+ms; MSG m; do{ while(PeekMessageA(&m,0,0,0,1)){TranslateMessage(&m);DispatchMessageA(&m);} Sleep(5);}while((int)(t-GetTickCount())>0); }
static IDXGISwapChain*sc(HWND w){ DXGI_SWAP_CHAIN_DESC s={{160,120,{0,0},DXGI_FORMAT_B8G8R8A8_UNORM},{1,0},DXGI_USAGE_RENDER_TARGET_OUTPUT,1,w,TRUE,DXGI_SWAP_EFFECT_DISCARD,0}; IDXGISwapChain*x=0; HRESULT h=f->CreateSwapChain(d,&s,&x); if(h)printf("swapchain %lx\n",h); return x; }
static void draw(IDXGISwapChain*s,float g){ ID3D11Texture2D*t=0; s->GetBuffer(0,T2D,(void**)&t); ID3D11RenderTargetView*v=0; d->CreateRenderTargetView(t,0,&v); float k[4]={g,g,g,1}; c->ClearRenderTargetView(v,k); v->Release(); t->Release(); s->Present(0,0); }
int main(int n,char**a){ int N=atoi(a[2]); const char*m=a[1]; D3D11CreateDevice(0,D3D_DRIVER_TYPE_HARDWARE,0,D3D11_CREATE_DEVICE_BGRA_SUPPORT,0,0,D3D11_SDK_VERSION,&d,0,&c); IDXGIDevice*x; IDXGIAdapter*y; d->QueryInterface(DD,(void**)&x); x->GetAdapter(&y); y->GetParent(FF,(void**)&f);
 WNDCLASSA k={0,DefWindowProcA,0,0,GetModuleHandleA(0),0,LoadCursor(0,IDC_ARROW),0,0,"winswap"}; RegisterClassA(&k); HWND w=CreateWindowExA(WS_EX_NOACTIVATE|WS_EX_TOOLWINDOW,"winswap","t",WS_POPUP|WS_VISIBLE|WS_CLIPCHILDREN,40,700,200,140,0,0,k.hInstance,0); pump(300);
 HWND q=CreateWindowA("winswap","c",WS_CHILD|WS_VISIBLE,0,0,160,120,w,0,k.hInstance,0); IDXGISwapChain*s=sc(q); draw(s,.3f); pump(300);
 for(int i=0;i<N;i++){ if(!strncmp(m,"resize",6)){ int W=120+(i%5)*8; SetWindowPos(q,0,0,0,W,100,SWP_NOZORDER); s->ResizeBuffers(1,W,100,DXGI_FORMAT_UNKNOWN,0);} if(!strncmp(m,"child",5)){ s->Release(); DestroyWindow(q); q=CreateWindowA("winswap","c",WS_CHILD|WS_VISIBLE,0,0,160,120,w,0,k.hInstance,0); s=sc(q);} if(!strcmp(m,"hide")){ ShowWindow(q,i%2?SW_SHOW:SW_HIDE);} draw(s,i%2?.4f:.6f); pump(60); draw(s,.5f); pump(60); if(strstr(m,"8"))for(int j=0;j<12;j++){draw(s,.3f+j*.03f);pump(20);} }
 if(!strcmp(m,"fps")){ DWORD t=GetTickCount(); int k=0; while(GetTickCount()-t<4000){draw(s,(k&255)/255.f);k++;pump(0);} printf("%d frames in 4 s\n",k);}
 pump(500); printf("%s %d done\n",m,N); return 0; }
