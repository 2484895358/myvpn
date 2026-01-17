#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "请以 root 身份运行此脚本"
  exit 1
fi

SERVER_IP="${SERVER_IP:-}"
SNI_HOST="${SNI_HOST:-www.cloudflare.com}"
DEST_HOSTPORT="${DEST_HOSTPORT:-www.cloudflare.com:443}"
TEST_URL="${TEST_URL:-https://www.msftconnecttest.com/connecttest.txt}"

echo "更新系统与安装依赖"
apt update
apt install -y curl unzip openssl python3 uuid-runtime

if ! command -v xray >/dev/null 2>&1; then
  echo "安装 Xray"
  curl -fsSL https://github.com/XTLS/Xray-install/raw/main/install-release.sh -o /tmp/xray-install.sh
  bash /tmp/xray-install.sh install
fi

if ! command -v xray >/dev/null 2>&1; then
  echo "xray 二进制仍未找到，安装失败" >&2
  exit 1
fi

UUID=$(uuidgen)
SHORT_ID=$(openssl rand -hex 8)
XRAY_BIN=$(command -v xray)
TMP_PRIV="/tmp/reality_priv.pem"
openssl genpkey -algorithm X25519 -out "$TMP_PRIV" >/dev/null 2>&1
# Reality 需要 URL-safe Base64（-_, 无 = padding）
PRIVATE_KEY=$(openssl pkey -in "$TMP_PRIV" -outform DER | tail -c 32 | base64 -w0 | tr '+/' '-_' | tr -d '=')
PUBLIC_KEY=$(openssl pkey -in "$TMP_PRIV" -pubout -outform DER | tail -c 32 | base64 -w0 | tr '+/' '-_' | tr -d '=')

mkdir -p /usr/local/etc/xray

if [ -z "$SERVER_IP" ]; then
  SERVER_IP="$(ip -o -4 addr show dev eth0 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n1 || true)"
fi
if [ -z "$SERVER_IP" ]; then
  SERVER_IP="$(curl -fsS --max-time 2 http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address 2>/dev/null || true)"
fi

cat <<JSON > /usr/local/etc/xray/config.json
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "port": 443,
      "protocol": "vless",
      "settings": {
        "clients": [
          { "id": "$UUID", "flow": "xtls-rprx-vision" }
        ],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "show": false,
          "dest": "$DEST_HOSTPORT",
          "xver": 0,
          "serverNames": ["$SNI_HOST"],
          "privateKey": "$PRIVATE_KEY",
          "shortIds": ["$SHORT_ID"]
        }
      }
    }
  ],
  "outbounds": [
    { "protocol": "freedom", "tag": "direct" }
  ]
}
JSON

systemctl daemon-reload >/dev/null
systemctl restart xray
systemctl enable xray

cat <<YAML > /root/clash-meta.yaml
port: 7890
socks-port: 7891
allow-lan: true
mode: rule
log-level: info

proxies:
  - name: SGP-Reality
    type: vless
    server: $SERVER_IP
    port: 443
    uuid: $UUID
    udp: true
    tls: true
    flow: xtls-rprx-vision
    servername: $SNI_HOST
    client-fingerprint: chrome
    reality-opts:
      public-key: $PUBLIC_KEY
      short-id: $SHORT_ID

proxy-groups:
  - name: PROXY
    type: url-test
    url: $TEST_URL
    interval: 300
    tolerance: 50
    proxies:
      - SGP-Reality

rules:
  - IP-CIDR,10.0.0.0/8,DIRECT
  - IP-CIDR,172.16.0.0/12,DIRECT
  - IP-CIDR,192.168.0.0/16,DIRECT
  - MATCH,PROXY
YAML

cat <<INFO
部署完成：
  Server: ${SERVER_IP:-<你的服务器IP>}:443
  UUID: $UUID
  ShortId: $SHORT_ID
  Reality PublicKey: $PUBLIC_KEY
  SNI/Dest: $SNI_HOST / $DEST_HOSTPORT
  配置路径: /usr/local/etc/xray/config.json
  Clash Meta 配置: /root/clash-meta.yaml

v2rayN 分享链接：
vless://$UUID@${SERVER_IP:-<你的服务器IP>}:443?encryption=none&security=reality&sni=$SNI_HOST&fp=chrome&pbk=$PUBLIC_KEY&sid=$SHORT_ID&flow=xtls-rprx-vision&type=tcp#SGP-Reality

请用以上参数更新客户端（v2rayN/Clash Meta），并确保 DO 防火墙放行 TCP 443。
INFO
