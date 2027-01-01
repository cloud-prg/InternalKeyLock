# 内键锁 · InternalKeyLock

**一个开关，单独关闭 MacBook 内置键盘。外接键盘和触控板照常用。**

把机械键盘放在 MacBook 键盘上，或者擦拭键帽时，关掉开关就能避免误触。无需先接外接键盘。没有外接键盘时，保留触控板就能重新打开开关。

免费开源 · MIT · 本地运行 · 无需联网或注册

[下载页](https://internalkeylock.cloud-prg.workers.dev) · [GitHub Release](https://github.com/cloud-prg/InternalKeyLock/releases/latest) · [报告问题](https://github.com/cloud-prg/InternalKeyLock/issues)

## 每天怎么用

在「聚焦」搜索 **内键锁**，或打开 `~/Applications/内键锁.app`。开关控制的是**内置键盘本身**。

| 窗口状态 | 菜单栏 | 实际含义 |
| --- | --- | --- |
| 内置键盘已开启 | 内键开 | 可以使用内置键盘 |
| 内置键盘已关闭 | 内键关 | 后台已独占内置键盘，点击开关恢复 |
| 未能关闭键盘 | 未锁 ⚠ | 还没锁住，程序会重试。点击开关取消 |
| 后台未连接 | 未连接 | 状态未知，请先检查服务 |

**点黄色按钮或按 ⌘M** 就能把窗口收进菜单栏。点红色关闭按钮也会保留开关状态。**单击菜单栏文字**重新打开窗口，**右键点击菜单栏文字**退出并恢复键盘。外接键盘断开不会自动解锁。

后台服务随系统启动。重启后默认允许输入，需要打开应用再关一次开关。要让窗口随登录打开，可在「系统设置 → 通用 → 登录项与扩展」里添加内键锁。

## 安装前先看

- 已在一台 Apple Silicon MacBook、macOS 27.3 上验证。其他机型和系统版本未验证。只匹配名为 `Apple Internal Keyboard / Trackpad`、传输类型为 `FIFO`、标记为内置的键盘接口。找不到唯一匹配时会停止构建。
- 发布的是**源码包**。后台绑定构建时的用户 ID 和客户端签名哈希，请在要使用的 Mac 上用日常登录账号构建。请勿把编译产物直接复制给另一位用户。
- 需要 Xcode 命令行工具、管理员验证和后台服务的「输入监控」授权。使用本地签名，未经 Apple 公证。安装前请检查脚本。若系统阻止运行，请保留系统安全设置。
- 不控制电源键、Touch ID 或开机解锁界面。锁屏前若要用内置键盘输入密码，请先恢复键盘。睡眠唤醒和长时间运行仍需更多设备验证。

## 首次安装

1. 下载并解压发布页的源码包，在解压目录打开终端。没有命令行工具时先运行 `xcode-select --install`，等待安装完成。
2. 在当前用户下运行以下命令。安装脚本会编译、检查设备、生成本地安装包并请求管理员验证。无需给整条命令加 sudo。

   ```sh
   sh package.sh
   ```

3. 打开「系统设置 → 隐私与安全 → 输入监控」，点 **＋**，按 **⌘⇧G**，粘贴下面的完整路径，选择并打开 **内键锁服务** 的权限。只给「内键锁」窗口授权无法代替这一步。

   ```text
   /Library/Application Support/InternalKeyLock/内键锁服务.app
   ```

4. 让后台重新加载权限。首次设置可能再次要求管理员密码，正常切换无需重复授权。

   ```sh
   sudo launchctl kickstart -k system/local.internalkeylock.service
   open "$HOME/Applications/内键锁.app"
   ```

5. 在空白文本中先试两个键盘，再关闭开关。确认内置键盘不出字、外接键盘仍能打字，并用触控板重新打开开关。

## 出问题时

**想立即恢复输入**　右键点击「内键关」退出。窗口卡住时，在「活动监视器」退出 `InternalKeyLock`。客户端断开后服务会释放设备。仍无法输入时，可用鼠标或触控板从苹果菜单重新启动。

**显示未锁或 e00002e2**　检查「内键锁服务」的输入监控权限，再执行上面的重启服务命令。若另一款工具也在控制内置键盘，先退出那款工具再试。

**后台未连接**　用以下命令查看服务是否为 `running`。若更新过程序，请退出旧版，用同一账号重新运行完整安装，避免客户端与服务版本不匹配。

```sh
launchctl print system/local.internalkeylock.service
```

## 隐私和工作原理

系统级服务以管理员权限运行，通过 XPC 校验客户端的代码签名哈希、用户 ID 和当前控制台用户。它只对目标键盘调用 IOKit 的独占打开接口，排除指针和触控设备。源码没有按键内容回调、输入日志或网络请求。窗口每两秒核对状态，唤醒后重新检查。退出应用或切换用户会释放设备。

## 验证与卸载

`sh build.sh` 只构建和检查设备。`sh test.sh` 使用临时用户级服务模拟独占，验证锁定、再次锁定和释放，不能代替真机测试。

卸载时先右键菜单栏退出，再执行以下命令。它们只停止并移除内键锁的启动项。

```sh
sudo launchctl bootout system/local.internalkeylock.service
sudo rm -f /Library/LaunchDaemons/local.internalkeylock.service.plist
```

在访达中将 `~/Applications/内键锁.app` 和 `/Library/Application Support/InternalKeyLock/内键锁服务.app` 移到废纸篓，并在输入监控中移除对应条目。
