-- Local drop-in updater.
-- Looks for slot.love.pending (and optional version.pending.txt) in the install
-- folder, prompts in Chinese, then relaunches Slot.exe with --wait-pid so the
-- new process can swap files after this one has fully exited.
-- No remote HTTP check in this version: Updater.manifestUrl is a reserved hook.
-- Restart no longer uses restart-helper.vbs (the file may still sit in the
-- folder for compatibility, but it is not required).

local Updater = {}

Updater.manifestUrl = nil -- reserved; leave nil so no server errors are shown
Updater.installDir = nil
Updater.available = false
Updater.pendingVersion = nil
Updater.prompt = false      -- full dialog visible
Updater.banner = true       -- slim persistent banner when an update is waiting
Updater.status = nil        -- short-lived toast after 「检查更新」
Updater.statusAge = 0
Updater.checkInterval = 3
Updater.checkTimer = 0
Updater.restarting = false
Updater.loaded = false
Updater.lastError = nil

-- UI hit targets, filled by UI.drawUpdate
Updater.hits = {
  check = nil,
  apply = nil,
  later = nil,
  banner = nil,
}

local function osName()
  if love and love.system and love.system.getOS then
    local ok, name = pcall(love.system.getOS)
    if ok and type(name) == "string" then return name end
  end
  return "Unknown"
end

local function isWindows()
  return osName() == "Windows"
end

local function getenv(k)
  if not os or not os.getenv then return nil end
  local ok, v = pcall(os.getenv, k)
  if ok and type(v) == "string" and v ~= "" then return v end
  return nil
end

local function dirname(path)
  if not path or path == "" then return nil end
  return path:match("^(.*)[/\\][^/\\]+$") or path
end

function Updater.join(a, b)
  if not a or a == "" then return b end
  local last = a:sub(-1)
  if last == "/" or last == "\\" then
    return a .. b
  end
  local sep = isWindows() and "\\" or "/"
  return a .. sep .. b
end

-- Windows file APIs must be called as wide-char: the install folder name is
-- often Chinese, and Lua's os.rename / io.open use ANSI APIs.
local ffi = nil
local kernel32 = nil
if isWindows() then
  local ok, lib = pcall(require, "ffi")
  if ok then
    ffi = lib
    pcall(function()
      ffi.cdef[[
        int MultiByteToWideChar(unsigned int cp, unsigned long flags, const char *src, int srclen, unsigned short *dst, int dstlen);
        unsigned long GetFileAttributesW(const unsigned short *path);
        int DeleteFileW(const unsigned short *path);
        int MoveFileW(const unsigned short *existing, const unsigned short *newpath);
        unsigned long GetCurrentProcessId(void);
        unsigned long GetLastError(void);
        void *CreateFileW(const unsigned short *path, unsigned long access, unsigned long share, void *sec, unsigned long disp, unsigned long flags, void *template);
        int ReadFile(void *file, void *buf, unsigned long n, unsigned long *read, void *overlapped);
        int WriteFile(void *file, const void *buf, unsigned long n, unsigned long *written, void *overlapped);
        int CloseHandle(void *h);
        unsigned long GetFileSize(void *h, unsigned long *high);
        int WideCharToMultiByte(unsigned int cp, unsigned long flags, const unsigned short *src, int srclen, char *dst, int dstlen, const char *def, int *used);
        unsigned long GetModuleFileNameW(void *module, unsigned short *filename, unsigned long size);
        void *OpenProcess(unsigned long access, int inherit, unsigned long pid);
        unsigned long WaitForSingleObject(void *handle, unsigned long ms);
        void Sleep(unsigned long ms);
        typedef struct {
          unsigned long cb;
          unsigned short *lpReserved;
          unsigned short *lpDesktop;
          unsigned short *lpTitle;
          unsigned long dwX;
          unsigned long dwY;
          unsigned long dwXSize;
          unsigned long dwYSize;
          unsigned long dwXCountChars;
          unsigned long dwYCountChars;
          unsigned long dwFillAttribute;
          unsigned long dwFlags;
          unsigned short wShowWindow;
          unsigned short cbReserved2;
          unsigned char *lpReserved2;
          void *hStdInput;
          void *hStdOutput;
          void *hStdError;
        } STARTUPINFOW;
        typedef struct {
          void *hProcess;
          void *hThread;
          unsigned long dwProcessId;
          unsigned long dwThreadId;
        } PROCESS_INFORMATION;
        int CreateProcessW(
          const unsigned short *app,
          unsigned short *cmdline,
          void *procAttr,
          void *threadAttr,
          int inherit,
          unsigned long flags,
          void *env,
          const unsigned short *cwd,
          STARTUPINFOW *si,
          PROCESS_INFORMATION *pi
        );
      ]]
      kernel32 = ffi.C
    end)
  end
end

local function toWide(str)
  if not (ffi and kernel32) then return nil end
  str = tostring(str or "")
  local n = kernel32.MultiByteToWideChar(65001, 0, str, #str, nil, 0)
  if n <= 0 then return nil end
  local buf = ffi.new("unsigned short[?]", n + 1)
  kernel32.MultiByteToWideChar(65001, 0, str, #str, buf, n)
  buf[n] = 0
  return buf
end

local function fromWide(wbuf)
  if not (ffi and kernel32 and wbuf) then return nil end
  local n = kernel32.WideCharToMultiByte(65001, 0, wbuf, -1, nil, 0, nil, nil)
  if n <= 1 then return nil end
  local buf = ffi.new("char[?]", n)
  kernel32.WideCharToMultiByte(65001, 0, wbuf, -1, buf, n, nil, nil)
  return ffi.string(buf, n - 1)
end

local INVALID_HANDLE = nil
if ffi then
  INVALID_HANDLE = ffi.cast("void *", ffi.cast("intptr_t", -1))
end

local function winCreateFile(path, access, share, disp)
  if not (ffi and kernel32) then return nil end
  local w = toWide(path)
  if not w then return nil end
  -- FILE_ATTRIBUTE_NORMAL = 0x80
  local h = kernel32.CreateFileW(w, access, share, nil, disp, 0x80, nil)
  if h == nil or h == INVALID_HANDLE then return nil end
  return h
end

-- Read up to `limit` bytes (nil = the whole file). Returns a string, or nil on failure.
local function winRead(path, limit)
  if not path or path == "" then return nil end
  local GENERIC_READ = 0x80000000
  local FILE_SHARE_READ = 1
  local OPEN_EXISTING = 3
  local h = winCreateFile(path, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING)
  if not h then return nil end
  local n
  if limit and limit > 0 then
    n = limit
  else
    local size = kernel32.GetFileSize(h, nil)
    if size == 0xFFFFFFFF then
      kernel32.CloseHandle(h)
      return nil
    end
    if size == 0 then
      kernel32.CloseHandle(h)
      return ""
    end
    if size >= 0x7FFFFFFF then
      kernel32.CloseHandle(h)
      return nil
    end
    n = size
  end
  local buf = ffi.new("char[?]", n)
  local nread = ffi.new("unsigned long[1]")
  local ok = kernel32.ReadFile(h, buf, n, nread, nil)
  kernel32.CloseHandle(h)
  if ok == 0 then return nil end
  return ffi.string(buf, nread[0])
end

local function winWrite(path, data)
  if not path or path == "" then return false end
  local GENERIC_WRITE = 0x40000000
  local CREATE_ALWAYS = 2
  data = data or ""
  local h = winCreateFile(path, GENERIC_WRITE, 0, CREATE_ALWAYS)
  if not h then return false end
  if #data == 0 then
    kernel32.CloseHandle(h)
    return true
  end
  local nwritten = ffi.new("unsigned long[1]")
  local ok = kernel32.WriteFile(h, data, #data, nwritten, nil)
  kernel32.CloseHandle(h)
  return ok ~= 0 and nwritten[0] == #data
end

local function posixRead(path, limit)
  local f = io.open(path, "rb")
  if not f then return nil end
  local data
  if limit and limit > 0 then
    data = f:read(limit)
  else
    data = f:read("*a")
  end
  f:close()
  return data
end

function Updater.exists(path)
  if not path or path == "" then return false end
  if ffi and kernel32 then
    local w = toWide(path)
    if not w then return false end
    return kernel32.GetFileAttributesW(w) ~= 0xFFFFFFFF
  end
  local f = io.open(path, "rb")
  if f then
    f:close()
    return true
  end
  return false
end

function Updater.remove(path)
  if not path or path == "" then return false end
  if ffi and kernel32 then
    local w = toWide(path)
    if not w then return false end
    if kernel32.GetFileAttributesW(w) == 0xFFFFFFFF then return true end
    return kernel32.DeleteFileW(w) ~= 0
  end
  return os.remove(path) and true or not Updater.exists(path)
end

function Updater.rename(old, new)
  if not old or not new then return false end
  if ffi and kernel32 then
    local a, b = toWide(old), toWide(new)
    if not a or not b then return false end
    return kernel32.MoveFileW(a, b) ~= 0
  end
  local ok, err = os.rename(old, new)
  return ok and true or false, err
end

function Updater.readText(path)
  local data
  if ffi and kernel32 then
    data = winRead(path)
  end
  if data == nil then
    data = posixRead(path)
  end
  if not data then return nil end
  data = data:gsub("^\239\187\191", "") -- UTF-8 BOM
  data = data:gsub("\r\n", "\n"):gsub("\r", "\n")
  local line = data:match("^([^\n]+)") or data
  line = line:match("^%s*(.-)%s*$")
  if line == "" then return nil end
  return line
end

function Updater.writeText(path, text)
  local payload = tostring(text or "") .. "\n"
  if ffi and kernel32 then
    if winWrite(path, payload) then return true end
  end
  local f = io.open(path, "wb")
  if not f then return false end
  f:write(payload)
  f:close()
  return true
end

function Updater.readBytes(path)
  if not path or path == "" then return nil end
  if ffi and kernel32 then
    local data = winRead(path)
    if data ~= nil then return data end
  end
  return posixRead(path)
end

function Updater.isLoveArchive(path)
  -- Only the ZIP local/empty/span magic is needed; do not slurp the payload.
  if not path or path == "" then return false end
  local mag
  if ffi and kernel32 then
    mag = winRead(path, 4)
  end
  if mag == nil then
    mag = posixRead(path, 4)
  end
  return mag == "PK\003\004" or mag == "PK\005\006" or mag == "PK\007\008"
end

function Updater.parseVersion(str)
  if not str or str == "" then return nil end
  str = tostring(str):match("^%s*(.-)%s*$")
  local parts = {}
  for n in str:gmatch("%d+") do
    parts[#parts + 1] = tonumber(n) or 0
    if #parts >= 4 then break end
  end
  if #parts == 0 then return nil end
  return parts
end

function Updater.compareVersions(a, b)
  local pa, pb = Updater.parseVersion(a), Updater.parseVersion(b)
  if not pa and not pb then return 0 end
  if not pa then return -1 end
  if not pb then return 1 end
  local n = math.max(#pa, #pb)
  for i = 1, n do
    local x, y = pa[i] or 0, pb[i] or 0
    if x < y then return -1 end
    if x > y then return 1 end
  end
  return 0
end

local function looksLikeInstall(dir)
  if not dir or dir == "" then return false end
  return Updater.exists(Updater.join(dir, "version.txt"))
      or Updater.exists(Updater.join(dir, "slot.love"))
      or Updater.exists(Updater.join(dir, "slot.love.pending"))
      or Updater.exists(Updater.join(dir, "restart-helper.vbs"))
      or Updater.exists(Updater.join(dir, "Slot.exe"))
end

function Updater.resolveInstallDir()
  local override = getenv("SLOT_INSTALL_DIR")
  if override then return override end
  if Updater._overrideDir and Updater._overrideDir ~= "" then
    return Updater._overrideDir
  end

  local candidates = {}
  local src, base, cwd
  if love and love.filesystem then
    if love.filesystem.getSource then
      local ok, v = pcall(love.filesystem.getSource)
      if ok then src = v end
    end
    if love.filesystem.getSourceBaseDirectory then
      local ok, v = pcall(love.filesystem.getSourceBaseDirectory)
      if ok then base = v end
    end
    if love.filesystem.getWorkingDirectory then
      local ok, v = pcall(love.filesystem.getWorkingDirectory)
      if ok then cwd = v end
    end
  end
  if src and tostring(src):match("%.love$") then
    candidates[#candidates + 1] = dirname(src)
  end
  if base then candidates[#candidates + 1] = base end
  if cwd then candidates[#candidates + 1] = cwd end

  for _, dir in ipairs(candidates) do
    if looksLikeInstall(dir) then return dir end
  end
  return nil
end

function Updater.currentVersion()
  local ok, Version = pcall(require, "src.version")
  if ok and type(Version) == "table" and Version.string then
    return Version.string
  end
  return "?"
end

function Updater.pendingPath(dir)
  dir = dir or Updater.installDir
  if not dir then return nil end
  return Updater.join(dir, "slot.love.pending")
end

function Updater.inspectPending(dir)
  dir = dir or Updater.installDir
  if not dir then return false, nil, "no-install-dir" end
  local pending = Updater.join(dir, "slot.love.pending")
  if not Updater.exists(pending) then
    return false, nil, "none"
  end
  if not Updater.isLoveArchive(pending) then
    -- Still being copied, or not a valid payload yet.
    return false, nil, "incomplete"
  end
  local ver = Updater.readText(Updater.join(dir, "version.pending.txt"))
  return true, ver, "ready"
end

function Updater.applyPending(dir)
  dir = dir or Updater.installDir
  if not dir then return false, "no-install-dir" end
  local pending = Updater.join(dir, "slot.love.pending")
  if not Updater.exists(pending) then
    -- Version-only pending is ignored; payload is required.
    return false, "none"
  end
  if not Updater.isLoveArchive(pending) then
    return false, "incomplete"
  end

  local target = Updater.join(dir, "slot.love")
  local bak    = Updater.join(dir, "slot.love.bak")
  if Updater.exists(bak) then
    Updater.remove(bak)
  end
  if Updater.exists(target) then
    local ok = Updater.rename(target, bak)
    if not ok then
      return false, "busy"
    end
  end
  local ok = Updater.rename(pending, target)
  if not ok then
    if Updater.exists(bak) then Updater.rename(bak, target) end
    return false, "swap-failed"
  end

  local verPending = Updater.join(dir, "version.pending.txt")
  if Updater.exists(verPending) then
    local verTarget = Updater.join(dir, "version.txt")
    local verBak    = Updater.join(dir, "version.bak.txt")
    if Updater.exists(verBak) then Updater.remove(verBak) end
    if Updater.exists(verTarget) then Updater.rename(verTarget, verBak) end
    if not Updater.rename(verPending, verTarget) then
      if Updater.exists(verBak) then Updater.rename(verBak, verTarget) end
    end
  end
  return true, "applied"
end

local function currentPid()
  if ffi and kernel32 then
    return tonumber(kernel32.GetCurrentProcessId())
  end
  return nil
end

local WINDOWED_FLAGS = {
  ["--windowed"] = true,
  ["--selftest"] = true,
  ["--demo"] = true,
  ["--demo-screenshots"] = true,
  ["--shots-v060"] = true,
}

function Updater.parseWaitPid(args)
  args = args or {}
  local pid
  -- ipairs: LÖVE keeps the executable / source at index 0 or negative keys.
  local n = 0
  for i, a in ipairs(args) do
    n = i
    a = tostring(a)
    if a == "--wait-pid" then
      pid = tonumber(args[i + 1])
    else
      local m = a:match("^%-%-wait%-pid=(%d+)$")
      if m then pid = tonumber(m) end
    end
  end
  -- Also scan non-list entries in case flags were stashed sparsely.
  if pid == nil and type(args) == "table" then
    for k, a in pairs(args) do
      if type(k) ~= "number" or k < 1 or k > n then
        a = tostring(a)
        if a == "--wait-pid" and type(k) == "number" then
          pid = tonumber(args[k + 1]) or pid
        else
          local m = a:match("^%-%-wait%-pid=(%d+)$")
          if m then pid = tonumber(m) end
        end
      end
    end
  end
  if pid and pid > 0 then return pid end
  return nil
end

function Updater.shouldStartFullscreen(args)
  if getenv("SLOT_WINDOWED") == "1" or getenv("SLOT_DEMO") == "1" or getenv("SLOT_SELFTEST") == "1" then
    return false
  end
  args = args or arg or {}
  for _, a in pairs(args) do
    if WINDOWED_FLAGS[tostring(a)] then return false end
  end
  return true
end

function Updater.openGameWindow(args)
  if not (love and love.window and love.window.setMode) then
    return false, "no-window-api"
  end
  if love.window.isOpen and love.window.isOpen() then
    return true, "already-open"
  end
  local fullscreen = Updater.shouldStartFullscreen(args)
  local ok, err = love.window.setMode(1400, 800, {
    fullscreen = fullscreen,
    fullscreentype = "desktop",
    vsync = 1,
    resizable = false,
    minwidth = 1400,
    minheight = 800,
    borderless = false,
    msaa = 0,
    highdpi = false,
    usedpiscale = false,
  })
  pcall(function()
    love.window.setTitle("转运试作 — 老虎机守塔")
  end)
  if ok then return true, fullscreen and "fullscreen" or "windowed" end
  return false, err or "set-mode-failed"
end

function Updater.currentExePath()
  if ffi and kernel32 then
    local n = 32768
    local buf = ffi.new("unsigned short[?]", n)
    local got = kernel32.GetModuleFileNameW(nil, buf, n)
    if got > 0 and got < n then
      return fromWide(buf)
    end
  end
  return nil
end

function Updater.resolveRelaunchExe(dir)
  if dir and dir ~= "" then
    local slot = Updater.join(dir, "Slot.exe")
    if Updater.exists(slot) then return slot end
  end
  local self = Updater.currentExePath()
  if self and tostring(self):lower():match("%.exe$") then
    return self
  end
  if dir and dir ~= "" then
    return Updater.join(dir, "Slot.exe")
  end
  return nil
end

function Updater.relaunchCommandLine(exe, pid)
  exe = tostring(exe or "Slot.exe")
  pid = tonumber(pid) or 0
  return '"' .. exe .. '" --wait-pid ' .. tostring(pid)
end

function Updater.relaunchPlan(dir, pid, exe)
  exe = exe or Updater.resolveRelaunchExe(dir)
  pid = tonumber(pid)
  return {
    method = "wait-pid",
    exe = exe,
    dir = dir,
    pid = pid,
    cmdline = Updater.relaunchCommandLine(exe, pid),
  }
end

local function defaultNowMs()
  if love and love.timer and love.timer.getTime then
    local ok, t = pcall(love.timer.getTime)
    if ok and type(t) == "number" then return t * 1000 end
  end
  return (os.clock() or 0) * 1000
end

local function defaultSleepMs(ms)
  ms = tonumber(ms) or 0
  if ms <= 0 then return end
  if ffi and kernel32 then
    kernel32.Sleep(ms)
    return
  end
  if love and love.timer and love.timer.sleep then
    love.timer.sleep(ms / 1000)
    return
  end
  -- Last resort: short busy wait is avoided; os.execute sleep is POSIX-only.
  if not isWindows() then
    os.execute("sleep " .. string.format("%.3f", ms / 1000))
  end
end

local function nativeIsAlive(pid)
  if not (ffi and kernel32) then return nil end
  local PROCESS_SYNCHRONIZE = 0x00100000
  local h = kernel32.OpenProcess(PROCESS_SYNCHRONIZE, 0, pid)
  if h == nil or h == ffi.NULL or (INVALID_HANDLE and h == INVALID_HANDLE) then
    return false
  end
  kernel32.CloseHandle(h)
  return true
end

local function posixIsAlive(pid)
  local f = io.open("/proc/" .. tostring(pid) .. "/stat", "r")
  if f then
    f:close()
    return true
  end
  return false
end

local function defaultIsAlive(pid)
  pid = tonumber(pid)
  if not pid or pid <= 0 then return false end
  local win = nativeIsAlive(pid)
  if win ~= nil then return win end
  return posixIsAlive(pid)
end

local function nativeWaitForPid(pid, timeoutMs)
  if not (ffi and kernel32) then return nil, "no-ffi" end
  local PROCESS_SYNCHRONIZE = 0x00100000
  local WAIT_OBJECT_0 = 0
  local h = kernel32.OpenProcess(PROCESS_SYNCHRONIZE, 0, pid)
  if h == nil or h == ffi.NULL or (INVALID_HANDLE and h == INVALID_HANDLE) then
    return true, "already-gone"
  end
  local r = kernel32.WaitForSingleObject(h, timeoutMs)
  kernel32.CloseHandle(h)
  if r == WAIT_OBJECT_0 then
    return true, "exited"
  end
  return false, "timeout"
end

-- Wait until pid has exited, then pause briefly so file locks can drop.
-- Returns true if the process is gone, false on timeout (caller should still
-- proceed: a manual launch remains the fallback).
-- opts.isAlive / opts.sleepMs / opts.nowMs / opts.useNative are for tests.
function Updater.waitForPid(pid, opts)
  opts = opts or {}
  pid = tonumber(pid)
  if not pid or pid <= 0 then
    return true, "no-pid"
  end
  local timeoutMs = opts.timeoutMs or 30000
  local graceMs = opts.graceMs
  if graceMs == nil then graceMs = 300 end
  local pollMs = opts.pollMs or 400
  local isAlive = opts.isAlive or defaultIsAlive
  local sleepMs = opts.sleepMs or defaultSleepMs
  local nowMs = opts.nowMs or defaultNowMs
  local useNative = opts.useNative
  if useNative == nil then
    useNative = (opts.isAlive == nil) and (ffi and kernel32) and true or false
  end

  if useNative then
    local ok, reason = nativeWaitForPid(pid, timeoutMs)
    if graceMs > 0 then sleepMs(graceMs) end
    if ok == nil then
      return false, reason or "native-wait-failed"
    end
    return ok, reason
  end

  if not isAlive(pid) then
    if graceMs > 0 then sleepMs(graceMs) end
    return true, "already-gone"
  end
  local start = nowMs()
  while isAlive(pid) do
    if (nowMs() - start) >= timeoutMs then
      if graceMs > 0 then sleepMs(graceMs) end
      return false, "timeout"
    end
    sleepMs(pollMs)
  end
  if graceMs > 0 then sleepMs(graceMs) end
  return true, "exited"
end

local function createProcessDetached(exe, cmdline, dir)
  if not (ffi and kernel32) then
    return false, "no-ffi"
  end
  local wApp = toWide(exe)
  local wCmd = toWide(cmdline)
  local wDir = dir and toWide(dir) or nil
  if not wApp or not wCmd then
    return false, "wide-path-failed"
  end
  local si = ffi.new("STARTUPINFOW")
  si.cb = ffi.sizeof(si)
  local pi = ffi.new("PROCESS_INFORMATION")
  local CREATE_NEW_PROCESS_GROUP = 0x00000200
  local CREATE_BREAKAWAY_FROM_JOB = 0x01000000
  local flags = CREATE_NEW_PROCESS_GROUP + CREATE_BREAKAWAY_FROM_JOB
  local ok = kernel32.CreateProcessW(wApp, wCmd, nil, nil, 0, flags, nil, wDir, si, pi)
  if ok == 0 then
    -- Some environments forbid breaking away from a job; try without it.
    flags = CREATE_NEW_PROCESS_GROUP
    ok = kernel32.CreateProcessW(wApp, wCmd, nil, nil, 0, flags, nil, wDir, si, pi)
  end
  if ok == 0 then
    local err = tonumber(kernel32.GetLastError()) or 0
    return false, "create-process-failed:" .. tostring(err)
  end
  if pi.hThread ~= nil and pi.hThread ~= ffi.NULL then
    kernel32.CloseHandle(pi.hThread)
  end
  if pi.hProcess ~= nil and pi.hProcess ~= ffi.NULL then
    kernel32.CloseHandle(pi.hProcess)
  end
  return true, tonumber(pi.dwProcessId)
end

-- Tests may assign Updater._spawnImpl to intercept the Windows spawn.
function Updater.spawnRelaunch(dir, pid)
  local plan = Updater.relaunchPlan(dir, pid)
  if not plan.exe or plan.exe == "" then
    return false, "no-exe", plan
  end
  if not plan.pid or plan.pid <= 0 then
    return false, "no-pid", plan
  end
  if Updater._spawnImpl then
    return Updater._spawnImpl(plan)
  end
  if not isWindows() then
    return false, "not-windows", plan
  end
  local ok, errOrPid = createProcessDetached(plan.exe, plan.cmdline, dir)
  return ok, errOrPid, plan
end

function Updater.requestRestart()
  if Updater.restarting then return true end
  Updater.restarting = true
  local dir = Updater.installDir
  if isWindows() and dir then
    local ok, err = Updater.spawnRelaunch(dir, currentPid())
    if not ok then
      Updater.lastError = err
      -- Still quit: the next manual launch will apply the pending files.
    end
  elseif dir then
    -- Linux / macOS: try to swap now (works if the payload is not locked).
    -- If the file is busy, the next launch's launcher will apply it.
    Updater.applyPending(dir)
  end
  if love and love.event then
    love.event.quit()
  end
  return true
end

function Updater.refresh()
  local ready, ver, reason = Updater.inspectPending(Updater.installDir)
  if ready then
    if not Updater.available then
      Updater.prompt = true
    end
    Updater.available = true
    Updater.pendingVersion = ver
    Updater.banner = true
    return true, ver, reason
  end
  Updater.available = false
  Updater.pendingVersion = nil
  Updater.prompt = false
  Updater.banner = false
  return false, nil, reason
end

function Updater.setStatus(text, duration)
  Updater.status = text
  Updater.statusAge = duration or 3.2
end

function Updater.checkNow()
  -- Reserved remote hook: do nothing (and never surface an error) when unset.
  if type(Updater.manifestUrl) == "string" and Updater.manifestUrl ~= "" then
    -- Intentionally empty in this version.
  end
  local ready, ver, reason = Updater.refresh()
  if ready then
    Updater.prompt = true
    Updater.status = nil
    return "available", ver
  end
  if reason == "incomplete" then
    Updater.setStatus("更新文件尚未写完，请过一会再试。")
    return "incomplete"
  end
  if not Updater.installDir then
    Updater.setStatus("已是最新版本。")
    return "no-dir"
  end
  Updater.setStatus("已是最新版本。")
  return "current"
end

function Updater.load(args)
  Updater.loaded = true
  -- Allow --install-dir=PATH for tests.
  args = args or (arg or {})
  for _, a in ipairs(args) do
    local p = tostring(a):match("^%-%-install%-dir=(.+)$")
    if p then Updater._overrideDir = p end
  end
  Updater.installDir = Updater.resolveInstallDir()
  Updater.checkTimer = 0
  Updater.refresh()
  -- If a pending update was already sitting in the folder when the game
  -- launched, the launcher should have applied it. If we still see it here,
  -- either apply failed or we are running the old payload; prompt.
end

function Updater.update(dt)
  if not Updater.loaded then return end
  if Updater.status then
    Updater.statusAge = Updater.statusAge - dt
    if Updater.statusAge <= 0 then
      Updater.status = nil
    end
  end
  Updater.checkTimer = Updater.checkTimer + dt
  if Updater.checkTimer >= Updater.checkInterval then
    Updater.checkTimer = 0
    Updater.refresh()
  end
end

-- Test helper used by the screenshot demo and selftest.
function Updater.debugForcePrompt(version)
  Updater.available = true
  Updater.pendingVersion = version or "0.3.1"
  Updater.prompt = true
  Updater.banner = true
end

function Updater.debugClearPrompt()
  Updater.available = false
  Updater.pendingVersion = nil
  Updater.prompt = false
  Updater.banner = false
  Updater.status = nil
end

return Updater
