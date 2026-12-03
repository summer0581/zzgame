# 游戏内更新（给打包和投放用）

玩家双击 `Slot.exe`。安装目录里是「稳定的启动器 + 可替换的游戏包」：

```
转运试作-windows/
  Slot.exe              启动器（love.exe 融了 launcher.love；0.4.4 换过一次，之后一般不用换）
  slot.love             游戏本体（以后的常规更新只换这个）
  version.txt           当前版本号，目前是 0.5.0
  restart-helper.vbs    旧重启助手，已不再使用，可留在文件夹里
  使用说明.txt
  *.dll, game.ico, license.txt, readme.txt
```

`Slot.exe` 启动时会先应用目录里的 `slot.love.pending`（如果有），再挂载旁边的 `slot.love`。游戏改动进入 `slot.love`，一般不必再换 `Slot.exe`。

## 第一次放到他现有的安装目录

他现在的目录是：

`C:\Users\admin\Desktop\转运试作-windows\`

里面还是旧的「整包融合」`Slot.exe`（没有旁边的 `slot.love`）。要先关掉游戏，再把下面这些文件覆盖进去（不要整个解压、不要删 DLL）：

来自 `delivery/update-drop/`：

- `Slot.exe`（新启动器，必须先关游戏才能覆盖）
- `slot.love`
- `version.txt`
- `使用说明.txt`（可选，建议一起换）

覆盖后双击原来的 `Slot.exe` 即可。左上角应显示 `v0.5.0`。

## 以后推送更新（不用压缩包、不用解压）

1. 在 `src/version.lua` 里把版本号往上加一档，重新跑 `./pack.sh`。
2. 把这两个文件复制到他的安装目录：

   - `slot.love.pending`（也就是新的 `slot.love` 改个名）
   - `version.pending.txt`（新的 `version.txt` 改个名）

   现成文件在 `delivery/update-drop/later-update/`（每次打包后会按当前版本生成一份）。

3. 如果游戏正在运行，画面上会提示「发现新版本，点击后重启即可」。点「重启并更新」后，当前窗口会先再启动一个 `Slot.exe --wait-pid <旧进程>`，然后自己退出；新进程等到旧进程完全结束后，再替换 pending 文件并进入游戏。不再调用 `restart-helper.vbs`。如果自动打开失败，手动再双击 `Slot.exe` 仍会完成替换。
4. 如果游戏当时没开，下次双击 `Slot.exe` 时启动器会直接完成替换，玩家进游戏就是新版本。

不要直接覆盖正在运行时的 `slot.love`（文件可能被占用）。不要覆盖正在运行的 `Slot.exe`。以后常规更新不需要动 `Slot.exe`。

例外：0.4.2 修了「安装目录含中文时，游戏会把已写完的 pending 误报成尚未写完」。检测逻辑在启动器里也有一份，所以那一次必须先关游戏，再同时覆盖 `Slot.exe`、`slot.love` 和 `version.txt`。只放 pending 文件不够。

0.4.3 只改游戏本体（去掉左侧基地塔、基地生命改为 7 点、整理战场顶栏），不必再换 `Slot.exe`。把 `later-update/` 里的 `slot.love.pending` 和 `version.pending.txt` 放到安装目录即可。

0.4.4 把自动重启从 `restart-helper.vbs` 改成了由 `Slot.exe` 自己等待旧进程。检测与等待逻辑都在启动器里，所以那一次必须先关游戏，再同时覆盖 `Slot.exe`、`slot.love` 和 `version.txt`。只放 pending 文件不够，旧启动器不会处理 `--wait-pid`。

0.5.0 只改游戏本体：合成改为按等级吸收，6 / 14 级转职，30 / 60 / 90 级觉醒。不必再换 `Slot.exe`。把 `later-update/` 里的 `slot.love.pending` 和 `version.pending.txt` 放到安装目录即可。

这一版没有公开的在线检查地址，因此不会去访问服务器，也不会出现「服务器失败」之类的提示。「试试更新」只看安装目录里有没有 pending 文件。

## 打包

在本目录执行：

```bash
./pack.sh
```

会写出：

- `release/slot.love`、`release/Slot-win64.zip`、`release/slot-prototype-src.zip`、`release/launcher.love`
- `delivery/转运试作-windows.zip`、`delivery/转运试作-源码.zip`
- `delivery/update-drop/`（首次覆盖用的散文件 + `later-update/` 里的 pending 文件）
