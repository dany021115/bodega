// shtex.cpp: two Windows processes share D3D11 textures the ways programs do. shtex [N]: parent. Prints ok/FAIL lines.
#include <d3d11_1.h>
#include <dxgi1_2.h>
#include <stdio.h>
#include <stdlib.h>
static int fails; static void ok(int c, const char *w, HRESULT h = 0) { printf("%s %s (%lx)\n", c ? "ok  " : "FAIL", w, (long)h); fflush(stdout); if (!c) fails++; }
static ID3D11Device *dev; static ID3D11DeviceContext *ctx; static ID3D11Device1 *dev1;
static const GUID T2D = {0x6f15aaf2,0xd208,0x4e89,{0x9a,0xb4,0x48,0x95,0x35,0xd3,0x4f,0x9c}}, KM = {0x9d8e1289,0xd7b3,0x465f,{0x81,0x26,0x25,0x0e,0x34,0x9a,0xf8,0x5d}}, RES = {0x035f3ab4,0x482e,0x4e50,{0xb4,0x1f,0x8a,0x7f,0x8b,0xd8,0x96,0x0b}}, RES1 = {0x30961379,0x4609,0x4a41,{0x99,0x8e,0x54,0xfe,0x56,0x7e,0xe0,0xc1}}, D1 = {0xa04bfb29,0x08ef,0x43d6,{0xa4,0x9c,0xa9,0xbd,0xbd,0xcb,0xe6,0x86}};
static ID3D11Texture2D *make(UINT misc, HRESULT *h) { D3D11_TEXTURE2D_DESC d = {64,64,1,1,DXGI_FORMAT_B8G8R8A8_UNORM,{1,0},D3D11_USAGE_DEFAULT,D3D11_BIND_RENDER_TARGET|D3D11_BIND_SHADER_RESOURCE,0,misc}; ID3D11Texture2D *t = 0; *h = dev->CreateTexture2D(&d, 0, &t); return t; }
static void fill(ID3D11Texture2D *t, float r) { ID3D11RenderTargetView *v = 0; dev->CreateRenderTargetView(t, 0, &v); float c[4] = {r,0,0,1}; if (v) { ctx->ClearRenderTargetView(v, c); v->Release(); } ctx->Flush(); }
static int red(ID3D11Texture2D *t) { D3D11_TEXTURE2D_DESC d; t->GetDesc(&d); d.Usage = D3D11_USAGE_STAGING; d.BindFlags = 0; d.MiscFlags = 0; d.CPUAccessFlags = D3D11_CPU_ACCESS_READ; ID3D11Texture2D *s = 0; if (dev->CreateTexture2D(&d, 0, &s)) return -1; ctx->CopyResource(s, t); D3D11_MAPPED_SUBRESOURCE m; if (ctx->Map(s, 0, D3D11_MAP_READ, 0, &m)) return -2; int r = ((unsigned char *)m.pData)[2]; ctx->Unmap(s, 0); s->Release(); return r; }
int main(int c, char **v) { HRESULT h = D3D11CreateDevice(0, D3D_DRIVER_TYPE_HARDWARE, 0, D3D11_CREATE_DEVICE_BGRA_SUPPORT, 0, 0, D3D11_SDK_VERSION, &dev, 0, &ctx); if (h) { ok(0, "device", h); return 1; } dev->QueryInterface(D1, (void **)&dev1);
  if (c > 3) { // child: v[1]=keyed global, v[2]=NT keyed handle, v[3]=plain global
    ID3D11Texture2D *t = 0; IDXGIKeyedMutex *k = 0; h = dev->OpenSharedResource((HANDLE)(ULONG_PTR)strtoull(v[1],0,16), T2D, (void **)&t); ok(!h, "child opens the keyed texture", h);
    if (t && !t->QueryInterface(KM, (void **)&k)) { h = k->AcquireSync(1, 3000); ok(!h, "child gets the mutex", h); int r = red(t); ok(r == 255, "child reads what the parent drew"); fill(t, 0.5f); h = k->ReleaseSync(2); ok(!h, "child gives it back", h); } else ok(0, "child has a mutex");
    t = 0; h = dev1->OpenSharedResource1((HANDLE)(ULONG_PTR)strtoull(v[2],0,16), T2D, (void **)&t); ok(!h, "child opens an NT handle whose creator released the texture", h); if (t) ok(red(t) == 255, "and reads it");
    t = 0; h = dev->OpenSharedResource((HANDLE)(ULONG_PTR)strtoull(v[3],0,16), T2D, (void **)&t); ok(!h, "child opens a plain shared texture", h); if (t) ok(red(t) == 255, "and reads it"); return fails; }
  int n = c > 1 ? atoi(v[1]) : 20; HANDLE kh = 0, nt = 0, ph = 0; IDXGIResource *r; IDXGIResource1 *r1; IDXGIKeyedMutex *k = 0; ID3D11Texture2D *a, *b, *p;
  a = make(D3D11_RESOURCE_MISC_SHARED_KEYEDMUTEX, &h); ok(!h, "keyed texture", h); a->QueryInterface(KM, (void **)&k); a->QueryInterface(RES, (void **)&r); r->GetSharedHandle(&kh); r->Release(); h = k->AcquireSync(0, 1000); ok(!h, "parent gets the mutex", h); fill(a, 1); k->ReleaseSync(1);
  b = make(D3D11_RESOURCE_MISC_SHARED | D3D11_RESOURCE_MISC_SHARED_NTHANDLE, &h); ok(!h, "NT handle texture", h); fill(b, 1); red(b); b->QueryInterface(RES1, (void **)&r1); h = r1->CreateSharedHandle(0, DXGI_SHARED_RESOURCE_READ | DXGI_SHARED_RESOURCE_WRITE, 0, &nt); ok(!h, "NT handle", h); SetHandleInformation(nt, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT); r1->Release(); b->Release(); ctx->ClearState(); ctx->Flush();
  p = make(D3D11_RESOURCE_MISC_SHARED, &h); ok(!h, "plain shared texture", h); fill(p, 1); red(p); p->QueryInterface(RES, (void **)&r); r->GetSharedHandle(&ph); r->Release();
  { ID3D11Texture2D *t = 0; h = dev->OpenSharedResource(ph, T2D, (void **)&t); ok(!h, "the same process opens it too", h); if (t) { ok(red(t) == 255, "and reads it"); t->Release(); } }
  for (int i = 0; i < n; i++) { ID3D11Texture2D *t = make(D3D11_RESOURCE_MISC_SHARED_KEYEDMUTEX, &h); if (h) { ok(0, "many", h); break; } t->Release(); }
  char e[MAX_PATH], l[600]; GetModuleFileNameA(0, e, MAX_PATH); sprintf(l, "\"%s\" %llx %llx %llx", e, (unsigned long long)(ULONG_PTR)kh, (unsigned long long)(ULONG_PTR)nt, (unsigned long long)(ULONG_PTR)ph); STARTUPINFOA s = {sizeof s}; PROCESS_INFORMATION q; DWORD x = 99;
  if (CreateProcessA(0, l, 0, 0, TRUE, 0, 0, 0, &s, &q)) { WaitForSingleObject(q.hProcess, 60000); GetExitCodeProcess(q.hProcess, &x); } ok(!x, "child had no failures", x);
  h = k->AcquireSync(2, 3000); ok(!h, "parent gets the mutex again", h); int g = red(a); ok(g == 127 || g == 128, "parent reads what the child drew"); printf("%d failed\n", fails); return fails; }
