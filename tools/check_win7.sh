#!/bin/sh
# WalkerCut26: fails if a Windows program imports a DLL or a function that Windows 7 does not have.
#
#   tools/check_win7.sh <exe> [<exe> ...]
#
# The list: the DLLs that ship with Windows 7, and the functions of KERNEL32 added in Windows 8 and
# later that MinGW programs most often pick up (a function is searched by its exact name).
set -e
OBJDUMP=${OBJDUMP:-x86_64-w64-mingw32-objdump}
ALLOWED_DLLS="KERNEL32.dll msvcrt.dll bcrypt.dll ole32.dll OLEAUT32.dll USER32.dll GDI32.dll SHELL32.dll SHLWAPI.dll WS2_32.dll AVICAP32.dll ADVAPI32.dll COMCTL32.dll COMDLG32.dll WINMM.dll VERSION.dll IMM32.dll UxTheme.dll OPENGL32.dll Secur32.dll CRYPT32.dll dwmapi.dll dsound.dll winscard.dll libvlccore.dll"
# libvlccore.dll: the core of VLC, next to its plugins (dist/vlc)
NEWER_FUNCTIONS="GetSystemTimePreciseAsFileTime CreateFile2 CopyFile2 WaitOnAddress WakeByAddressSingle WakeByAddressAll SetThreadDescription GetThreadDescription InitializeSynchronizationBarrier EnterSynchronizationBarrier PrefetchVirtualMemory GetCurrentThreadStackLimits MapViewOfFileFromApp CreateFileMappingFromApp VirtualAllocFromApp VirtualProtectFromApp GetOverlappedResultEx CompareObjectHandles DiscardVirtualMemory OfferVirtualMemory ReclaimVirtualMemory GetFileInformationByName SetDefaultDllDirectories AddDllDirectory RemoveDllDirectory GetPackageFamilyName GetCurrentPackageId CreateRemoteThreadEx GetSystemCpuSetInformation VirtualAlloc2 MapViewOfFile3"
failed=0
for exe in "$@"; do
  imports=$($OBJDUMP -p "$exe" | awk '/DLL Name:/{dll=$3; next} dll && NF==3 && $2 ~ /^[0-9]+$/ {print dll" "$3}')
  # DLL names are compared without case: FPC writes kernel32.dll, MinGW KERNEL32.dll
  allowed=$(echo "$ALLOWED_DLLS" | tr 'A-Z' 'a-z')
  for dll in $(echo "$imports" | awk '{print tolower($1)}' | sort -u); do
    case " $allowed " in
      *" $dll "*) ;;
      *) echo "$exe: imports $dll, not checked for Windows 7"; failed=1 ;;
    esac
  done
  for function in $NEWER_FUNCTIONS; do
    if echo "$imports" | awk '{print $2}' | grep -qx "$function"; then
      echo "$exe: imports $function (Windows 8 or later)"; failed=1
    fi
  done
  echo "$exe: $(echo "$imports" | wc -l) imported functions checked"
done
exit $failed
