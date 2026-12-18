"""Launch the Windows renderer on a fresh, non-input Win32 desktop."""
import ctypes as c
from ctypes import wintypes as w
import msvcrt
import os
from pathlib import Path
import subprocess
import uuid
import _winapi


class Startup(c.Structure):
    _fields_ = [('cb', w.DWORD), ('reserved', w.LPWSTR), ('desktop', w.LPWSTR),
                ('title', w.LPWSTR), ('geometry', w.DWORD * 7), ('flags', w.DWORD),
                ('show', w.WORD), ('size', w.WORD), ('data', w.LPVOID),
                ('stdin', w.HANDLE), ('stdout', w.HANDLE), ('stderr', w.HANDLE)]


class Process(c.Structure):
    _fields_ = [('process', w.HANDLE), ('thread', w.HANDLE),
                ('pid', w.DWORD), ('tid', w.DWORD)]


user = c.WinDLL('user32', use_last_error=True)
kernel = c.WinDLL('kernel32', use_last_error=True)
user.CreateDesktopW.restype = w.HANDLE
user.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, w.LPVOID, w.DWORD, w.DWORD, w.LPVOID]
user.CloseDesktop.argtypes = [w.HANDLE]
kernel.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, w.LPVOID, w.LPVOID, w.BOOL,
                                  w.DWORD, w.LPVOID, w.LPCWSTR, c.POINTER(Startup), c.POINTER(Process)]


def run(cmd, stream, timeout):
    # Launch the engine itself so timeouts terminate the renderer, not a console wrapper.
    exe = Path(cmd[0])
    if exe.name.lower().endswith('_console.exe'):
        exe = exe.with_name(exe.name[:-12] + '.exe')
    name = 'Lakeside-' + uuid.uuid4().hex
    desktop = user.CreateDesktopW(name, None, None, 0, 0x0002, None)  # DESKTOP_CREATEWINDOW
    if not desktop:
        raise c.WinError(c.get_last_error())
    try:
        with open(os.devnull, 'rb') as null:
            inp, out = (msvcrt.get_osfhandle(f.fileno()) for f in (null, stream))
            info = Startup(cb=c.sizeof(Startup), desktop=name, flags=subprocess.STARTF_USESTDHANDLES,
                           stdin=inp, stdout=out, stderr=out)
            proc = Process()
            line = c.create_unicode_buffer(subprocess.list2cmdline([str(exe), *cmd[1:]]))
            os.set_handle_inheritable(inp, True)
            os.set_handle_inheritable(out, True)
            try:
                if not kernel.CreateProcessW(str(exe), line, None, None, True, subprocess.CREATE_NO_WINDOW,
                                             None, None, c.byref(info), c.byref(proc)):
                    raise c.WinError(c.get_last_error())
            finally:
                os.set_handle_inheritable(out, False)
        _winapi.CloseHandle(proc.thread)
        try:
            if _winapi.WaitForSingleObject(proc.process, int(timeout * 1000)) == _winapi.WAIT_TIMEOUT:
                raise subprocess.TimeoutExpired(cmd, timeout)
            return _winapi.GetExitCodeProcess(proc.process)
        except BaseException:
            _winapi.TerminateProcess(proc.process, 1)
            _winapi.WaitForSingleObject(proc.process, 5000)
            raise
        finally:
            _winapi.CloseHandle(proc.process)
    finally:
        user.CloseDesktop(desktop)
