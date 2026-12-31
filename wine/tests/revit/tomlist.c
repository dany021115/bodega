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
static void run(const char*dll,const char*cls){ HWND h; IRichEditOle*o=0; ITextDocument*d=0; ITextPara*p; long v; HRESULT hr; float f; PARAFORMAT2 pf;
 struct S s={"{\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 Plain title\\par{\\pntext\\f0 1.\\tab}{\\*\\pn\\pnlvlbody\\pnf0\\pnindent360\\pnstart1\\pndec{\\pntxta.}}\\fi-360\\li720 First\\par{\\pntext\\f0 2.\\tab}Second\\par\\pard Last\\par}"}; EDITSTREAM es={(DWORD_PTR)&s,0,in};
 printf("== %s\n",dll); LoadLibraryA(dll); h=CreateWindowA(cls,"",ES_MULTILINE,0,0,300,200,0,0,0,0); if(!h){ok(0,"window",GetLastError());return;}
 SendMessageA(h,EM_STREAMIN,SF_RTF,(LPARAM)&es); SendMessageA(h,EM_GETOLEINTERFACE,0,(LPARAM)&o); o->lpVtbl->QueryInterface(o,&IID_TD,(void**)&d);
 p=para(d,0,1); v=-1; hr=ITextPara_GetListLevelIndex(p,&v); ok(hr==S_OK&&v==0,"a plain paragraph is in no list",v); f=-1; hr=ITextPara_GetListTab(p,&f); ok(hr==S_OK,"its list tab is read",hr);
 hr=ITextPara_SetListLevelIndex(p,0); ok(hr==S_OK,"level 0 is accepted on a plain paragraph",hr); hr=ITextPara_SetListLevelIndex(p,2); ok(hr==S_OK,"a level is accepted on a plain paragraph",hr);
 v=-1; ITextPara_GetListLevelIndex(p,&v); ok(v==0,"and it is still in no list",v); v=-1; ITextPara_GetListType(p,&v); ok(v==0,"and has no list type",v); hr=ITextPara_SetListLevelIndex(p,-1); ok(hr==E_INVALIDARG,"a negative level is refused",hr); ITextPara_Release(p);
 p=para(d,13,14); v=-1; ITextPara_GetListType(p,&v); ok((v&0xffff)==tomListNumberAsArabic,"the second paragraph is numbered",v); v=-1; hr=ITextPara_GetListLevelIndex(p,&v); ok(v==1,"at the outermost level",v);
 hr=ITextPara_SetListLevelIndex(p,3); ok(hr==S_OK,"its level is set to 3",hr); v=-1; ITextPara_GetListLevelIndex(p,&v); ok(v==3,"and reads back as 3",v); ITextPara_Release(p);
 p=para(d,19,20); v=-1; ITextPara_GetListLevelIndex(p,&v); ok(v==1,"the next paragraph keeps its own level",v); ITextPara_Release(p);
 p=para(d,13,22); v=-1; hr=ITextPara_GetListLevelIndex(p,&v); ok(hr==S_OK&&v==tomUndefined,"two levels together read as undefined",v); hr=ITextPara_SetListLevelIndex(p,2); v=-1; ITextPara_GetListLevelIndex(p,&v); ok(v==2,"both are set at once",v); ITextPara_Release(p);
 SendMessageA(h,EM_UNDO,0,0); p=para(d,13,14); v=-1; ITextPara_GetListLevelIndex(p,&v); ok(v==3,"undo brings the first level back",v); 
 { ITextPara*q=0; hr=ITextPara_GetDuplicate(p,&q); if(q){ ITextPara_SetListLevelIndex(q,4); v=-1; ITextPara_GetListLevelIndex(q,&v); ok(v==4,"a copy holds its own level",v); v=-1; ITextPara_GetListLevelIndex(p,&v); ok(v==3,"without touching the text",v); ITextPara_Release(q);} else ok(0,"duplicate",hr);} ITextPara_Release(p);
 { char t[100]; GetWindowTextA(h,t,100); ok(!strncmp(t,"Plain title\r\nFirst\r\nSecond\r\nLast",31),"the text is untouched",strlen(t)); } DestroyWindow(h); }
int main(void){ OleInitialize(0); run("riched20.dll","RichEdit20W"); run("msftedit.dll","RICHEDIT50W"); printf("%d of %d failed\n",bad,n); return bad; }
