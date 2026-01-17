# 教程：一键部署 Xray Reality + 二级跳（使用 `deploy_xray_sg.sh`）

在 DigitalOcean（DO）上创建服务器（Droplet），通过 SSH 登录服务器，上传并运行一键脚本 `deploy_xray_sg.sh` 部署 **Xray + Reality**，并进一步实现 **二级跳（Sydney → US）**。

> 说明
> - 本仓库的脚本：`deploy_xray_sg.sh`
> - 你只需要一台电脑 + 一个 DO 账号即可开始。
下载vscode插件查看 Markdown Preview Enhanced
![alt text](image-2.png)
---

## 目录

- 1. 你将得到什么  
- 2. 准备工作
- 3. 在 DigitalOcean 创建服务器（Droplet）
- 4. 用 SSH 登录到服务器
- 5. 上传一键脚本到服务器
- 6. 运行 `deploy_xray_sg.sh` 部署 Xray Reality
- 7. 在客户端导入节点（Clash / v2rayN）
- 8. 二级跳：Sydney → US（中转到美国出口）
- 9. 如何测试延迟（直连 vs 二跳）
- 10. 常见问题排查
- 11. 安全建议（强烈建议看）

---

## 1) 你将得到什么

- 一个可用的 **VLESS + Reality** 节点（常用端口 `443`）
- 客户端配置（Clash / v2rayN）可直接使用
- 可选：在同一台“入口机（例如悉尼）”上实现 **二级跳到美国**（入口机转发到美国机作为出口）

---

## 2) 准备工作

你需要：
- 一个 DigitalOcean 账号（能创建 Droplet）
- 一台电脑（Windows/macOS/Linux 均可）
- 能访问服务器的 SSH 客户端：
  - Windows：PowerShell（推荐）或 Windows Terminal
  - macOS/Linux：自带终端即可


---

## 3) 在 DigitalOcean 创建服务器（Droplet）

1. 登录 DO 控制台 → 进入 Droplets
2. 点击 **Create Droplet**
![alt text](image.png)
3. 选择镜像（推荐）：
   - `Ubuntu 24.04 (LTS) x64`
4. 选择套餐（个人用建议）：
   - digitalocean送200$用一年,所以可以选6 6 4三台机子(最多三台)
   ![alt text](image-1.png)
5. 选择机房地区：
   - 想做二级跳：建议先建一台 **Sydney(悉尼), Bangalore(班加罗尔), Singapore(新加坡)这三个延迟最低（入口）**，再建一台 **US（出口）**
6. 认证方式（推荐 ssh）：
   - 选择 **sshkey**（方便）
    ssh-keygen -t ed25519 -C "do-vpn"

  一路回车即可；建议给私钥设置一个 passphrase

  生成后会有两份文件：

  - 私钥：~/.ssh/id_ed25519（只放自己电脑，别发别人）
  - 公钥：~/.ssh/id_ed25519.pub

  查看公钥并复制：

  cat ~/.ssh/id_ed25519.pub
   ![alt text](image-3.png)
   ![alt text](image-4.png)
7. Create Droplet 完成创建


---

## 4) 用 SSH 登录到服务器

拿到服务器 IP（Public IPv4），例如：`209.x.x.x`

### 4.1 Windows（PowerShell）

```bash
ssh root@你的服务器IP
```
![alt text](image-5.png)
第一次连接会提示指纹确认，输入 `yes`。

### 4.2 macOS / Linux（终端）

同样执行：

```bash
ssh root@你的服务器IP
```

---

## 5) 上传一键脚本到服务器

你要把仓库里的 `deploy_xray_sg.sh` 上传到服务器（例如 `/root/` 目录）。

下面给出三种最常用的方法，任选一种即可。

### 方法 A：scp（推荐，简单）

在你本机的终端/PowerShell 里执行（在本仓库目录下执行最方便）：

```bash
scp 脚本路径 root@服务器ip:~
```
比如 
scp d:/c++/wireguard/deploy_xray_sg.sh root@142.13.131.22:~
![alt text](image-6.png)
### 方法 B：WinSCP（Windows 图形界面）

1. 安装 WinSCP
2. 协议选 SFTP，地址填服务器 IP，用户名 `root`
3. 把 `deploy_xray_sg.sh` 拖到远端 `/root/` 目录

### 方法 C：VS Code Remote SSH

1. VS Code 安装 Remote - SSH 插件
2. 连接服务器后，把脚本上传到 `/root/`

---

## 6) 运行 `deploy_xray_sg.sh` 部署 Xray Reality

在服务器里执行：

```bash
cd /root
chmod +x deploy_xray_sg.sh
sudo bash deploy_xray_sg.sh
```
![alt text](image-7.png)
脚本会输出关键信息（请保存）：
- Server IP
- UUID
- ShortId
- Reality PublicKey
- SNI/Dest
- vless 分享链接

![alt text](image-8.png)

### 6.1 检查服务状态

```bash
sudo systemctl status xray --no-pager
```

### 6.2 开放端口（非常重要）我感觉无所谓毕竟小机子

Reality 通常监听 `443/TCP`。请确保：
- DO Cloud Firewall / 安全组 放行 `443/TCP`
- 如果你在系统启用了 `ufw`，也要放行：

```bash
sudo ufw allow 443/tcp
```

---

## 7) 在客户端导入节点（Clash / v2rayN）

### 7.1 v2rayN,推荐这个因为脚本专门写的导入v2ray

1. 复制脚本输出的 `vless://...` 链接
2. v2rayN：左上角配置项 → **从剪贴板导入分享链接**
3. 选择该节点并启用系统代理

![alt text](image-10.png)

### 7.2 Clash Verge（PC）

注意：订阅只接受 `http/https`，`vless://...` 不能直接当订阅链接。

两种方式：

**方式 A：用本地 YAML 配置导入（推荐）**
1. 把节点写进一个 `clash.yaml`（包含 `proxies/proxy-groups/rules`）
2. Clash Verge：`订阅` → `导入订阅` → 选择 `本地文件` → 选中该 `yaml`

**方式 B：把 `vless://...` 转成 YAML, 问ai就行**
把vless:// 丢给ai让他转为yaml


---

## 8) 二级跳：Sydney → US（中转到美国出口）

### 8.1 什么是二级跳

当你本地直连美国很慢（例如 700ms），但到悉尼还行（例如 200ms），并且 **悉尼 → 美国** 线路很稳定时，你可以：

> 客户端 → 悉尼（入口）→ 美国（出口）→ 目标网站

这样做通常能把美国“超烂路由”变成“更稳定的路由”，延迟一般接近：

`本地 → 悉尼` + `悉尼 → 美国`（再加少量转发开销）

### 8.2 准备两台服务器

你需要至少两台：
- 入口机：Sydney（运行 Xray inbound，客户端连它）
- 出口机：US（运行 Xray inbound，给入口机作为上游）

两台都用 `deploy_xray_sg.sh` 部署后，你会得到两条 `vless://...` 链接。

### 8.3 推荐方案：两端口切换两出口（易用、好排障）

在入口机（Sydney）上：
- `443` 入口 → 出口 A（US-A）
- `444` 入口 → 出口 B（US-B）

这样你在客户端只需要切端口/节点即可切换出口。

> 提示：如果你只想 1 个美国出口，就只保留一个端口/一个出口也行。

#### 8.3.1 在 Sydney 配置转发到 US（示例）

你需要修改 Sydney 的 Xray 配置：`/usr/local/etc/xray/config.json`，在入口机子 cat /usr/local/etc/xray/config.json 复制出和us机子搭建的vless:// 一起丢给ai,让他帮你修改成入口机中转到美国,修改好之后导入入口机的`/usr/local/etc/xray/config.json`


改完重启：

```bash
sudo systemctl restart xray
sudo systemctl status xray -l --no-pager
```
显示active就行了
