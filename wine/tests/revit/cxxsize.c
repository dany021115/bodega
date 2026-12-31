/* The room that __CxxQueryExceptionSize asks for must hold what __CxxRegisterExceptionObject writes. */
#include <windows.h>
#include <stdio.h>
typedef unsigned int (__cdecl *Q)(void); typedef int (__cdecl *R)(void*,void*); typedef void (__cdecl *U)(void*,int);
int main(void){ const char*n[]={"vcruntime140.dll","ucrtbase.dll","msvcr120.dll","msvcr100.dll","msvcrt.dll"}; int i,bad=0,all=0;
 for(i=0;i<5;i++){ HMODULE m=LoadLibraryA(n[i]); Q q=(Q)GetProcAddress(m,"__CxxQueryExceptionSize"); R r=(R)GetProcAddress(m,"__CxxRegisterExceptionObject"); U u=(U)GetProcAddress(m,"__CxxUnregisterExceptionObject");
  unsigned char b[256]; int k,over=0; unsigned s; EXCEPTION_RECORD rec={0}; CONTEXT c={0}; EXCEPTION_POINTERS ep={&rec,&c}; void*obj[4]={0};
  if(!q||!r||!u){printf("skip %s\n",n[i]);continue;}
  memset(b,0xCC,sizeof b); s=q(); rec.ExceptionCode=0xe06d7363; rec.NumberParameters=4; rec.ExceptionInformation[0]=0x19930520; rec.ExceptionInformation[1]=(ULONG_PTR)obj;
  r(&ep,b); for(k=s;k<256;k++) if(b[k]!=0xCC)over=k-s+1; u(b,1); all++; if(over)bad++;
  printf("%s %s: asks for %u bytes, writes %d past them\n",over?"FAIL":"ok  ",n[i],s,over); }
 printf("%d of %d failed\n",bad,all); return bad; }
