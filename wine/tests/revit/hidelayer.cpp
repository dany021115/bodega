// A Direct3D 11 swapchain in a child window whose parent, a plain child window too, is hidden and shown again. What it drew
// must go away with the parent, as Revit's drawing does when its Home page opens. Look at the window, called "hidelayer":
// red for 4 s, green for 4 s, red for 4 s, green for 4 s (now the swapchain's own window is hidden), red for 4 s.
#include <d3d11.h>
#include <stdio.h>

static ID3D11Device *device;
static ID3D11DeviceContext *context;
static IDXGISwapChain *chain;

static void draw(void)
{
    static const GUID texture = {0x6f15aaf2,0xd208,0x4e89,{0x9a,0xb4,0x48,0x95,0x35,0xd3,0x4f,0x9c}};
    static const float red[4] = {1, 0, 0, 1};
    ID3D11RenderTargetView *view = 0;
    ID3D11Texture2D *back = 0;

    chain->GetBuffer(0, texture, (void **)&back);
    device->CreateRenderTargetView(back, 0, &view);
    context->ClearRenderTargetView(view, red);
    view->Release();
    back->Release();
    chain->Present(0, 0);
}

static void wait(const char *what, int ms, bool drawing)
{
    DWORD end = GetTickCount() + ms;
    MSG m;

    puts(what);
    fflush(stdout);
    while ((int)(end - GetTickCount()) > 0)
    {
        while (PeekMessageA(&m, 0, 0, 0, PM_REMOVE)) { TranslateMessage(&m); DispatchMessageA(&m); }
        if (drawing) draw();
        Sleep(20);
    }
}

int main(void)
{
    WNDCLASSA c = {0, DefWindowProcA, 0, 0, GetModuleHandleA(0), 0, 0, CreateSolidBrush(RGB(0, 255, 0)), 0, "hidelayer"};
    HWND top, parent, child;

    RegisterClassA(&c);
    top = CreateWindowExA(WS_EX_NOACTIVATE, "hidelayer", "hidelayer", WS_POPUP | WS_VISIBLE | WS_CLIPCHILDREN, 60, 700, 240, 180, 0, 0, 0, 0);
    parent = CreateWindowA("hidelayer", "", WS_CHILD | WS_VISIBLE | WS_CLIPCHILDREN, 0, 0, 240, 180, top, 0, 0, 0);
    child = CreateWindowA("hidelayer", "", WS_CHILD | WS_VISIBLE, 0, 0, 240, 180, parent, 0, 0, 0);
    DXGI_SWAP_CHAIN_DESC d = {{240, 180, {0, 0}, DXGI_FORMAT_B8G8R8A8_UNORM}, {1, 0}, DXGI_USAGE_RENDER_TARGET_OUTPUT, 1, child, TRUE};
    if (D3D11CreateDeviceAndSwapChain(0, D3D_DRIVER_TYPE_HARDWARE, 0, 0, 0, 0, D3D11_SDK_VERSION, &d, &chain, &device, 0, &context))
        return puts("no device"), 1;
    draw();
    wait("shown", 4000, true);
    ShowWindow(parent, SW_HIDE);
    wait("parent hidden", 4000, false);
    ShowWindow(parent, SW_SHOW);
    wait("parent shown", 4000, false);
    ShowWindow(child, SW_HIDE);
    wait("child hidden", 4000, true);
    ShowWindow(child, SW_SHOW);
    wait("child shown", 4000, false);
    return 0;
}
