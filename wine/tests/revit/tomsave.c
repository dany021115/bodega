/* Paragraph list levels through the Text Object Model, in the order Revit's TextEngine.dll asks for them:
 * a paragraph's level index is read; when it is 0 its list tab and indents are read and a level is set. A failure there makes Revit drop the text. */
#define COBJMACROS
#define INITGUID
#include <windows.h>
#include <richedit.h>
#include <richole.h>
#include <tom.h>
#include <stdio.h>
DEFINE_GUID(IID_TD,0x8cc497c0,0xa1df,0x11ce,0x80,0x98,0x00,0xaa,0x00,0x47,0xbe,0x5d);
static int n,bad; static void ok(int c,const char*w,long a){ n++; if(!c)bad++; printf("%s %s (%ld / %#lx)\n",c?"ok  ":"FAIL",w,a,a); }
struct S{const char*p;}; static DWORD CALLBACK in(DWORD_PTR c,BYTE*b,LONG l,LONG*r){ struct S*s=(void*)c; LONG k=strlen(s->p); if(k>l)k=l; memcpy(b,s->p,k); s->p+=k; *r=k; return 0; }
static ITextPara* para(ITextDocument*d,long a,long b){ ITextRange*r; ITextPara*p=0; ITextDocument_Range(d,a,b,&r); ITextRange_GetPara(r,&p); ITextRange_Release(r); return p; }
struct O{char b[20000];int n;}; static DWORD CALLBACK out(DWORD_PTR c,BYTE*b,LONG l,LONG*r){ struct O*o=(void*)c; if(o->n+l>19999)l=19999-o->n; memcpy(o->b+o->n,b,l); o->n+=l; *r=l; return 0; }
static struct O A,B; static void save(HWND h,struct O*o){ EDITSTREAM e={(DWORD_PTR)o,0,out}; memset(o,0,sizeof*o); SendMessageA(h,EM_STREAMOUT,SF_RTF,(LPARAM)&e); }
static void run(const char*dll,const char*cls){ HWND h; IRichEditOle*o=0; ITextDocument*d=0; ITextPara*p; long i; HRESULT hr;
 struct S s={"{\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 Plain title\\par{\\pntext\\f0 1.\\tab}{\\*\\pn\\pnlvlbody\\pnf0\\pnindent360\\pnstart1\\pndec{\\pntxta.}}\\fi-360\\li720 First\\par{\\pntext\\f0 2.\\tab}Second\\par\\pard Last\\par}"}; EDITSTREAM es={(DWORD_PTR)&s,0,in};
 printf("== %s\n",dll); LoadLibraryA(dll); h=CreateWindowA(cls,"",ES_MULTILINE,0,0,300,200,0,0,0,0); if(!h){ok(0,"window",GetLastError());return;}
 SendMessageA(h,EM_STREAMIN,SF_RTF,(LPARAM)&es); SendMessageA(h,EM_GETOLEINTERFACE,0,(LPARAM)&o); o->lpVtbl->QueryInterface(o,&IID_TD,(void**)&d);
 save(h,&A); for(i=0;i<4;i++){ static const int at[]={0,13,19,26}; p=para(d,at[i],at[i]+1); hr=ITextPara_SetListLevelIndex(p,i+1); printf("set %#lx\n",hr); ITextPara_Release(p); }
 save(h,&B); ok(A.n>100,"RTF was written",A.n); ok(A.n==B.n&&!memcmp(A.b,B.b,A.n),"setting list levels leaves the saved RTF as it was",B.n); ok(!!strstr(A.b,"\\li720\\fi-360"),"a hanging list keeps its indents",0); { static struct O C; struct S r={B.b}; EDITSTREAM e={(DWORD_PTR)&r,0,in}; SendMessageA(h,EM_STREAMIN,SF_RTF,(LPARAM)&e); save(h,&C); ok(!strcmp(B.b,C.b),"RTF read again and saved again is the same",C.n); } ok(!strstr(B.b,"outlinelevel"),"no outline level is written",0); DestroyWindow(h); }
int main(void){ OleInitialize(0); run("riched20.dll","RichEdit20W"); run("msftedit.dll","RICHEDIT50W"); printf("%d of %d failed\n",bad,n); return bad; }
