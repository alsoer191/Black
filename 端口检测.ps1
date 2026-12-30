<#
  本机端口检测可视化工具
  用法：双击「启动端口检测.bat」，或在当前目录执行：
      pwsh -File .\端口检测.ps1
  参数：
      -Port 17530      实时页面使用的本地端口
      -SnapshotOnly    只生成离线快照「端口报告.html」，不启动本地服务
      -NoBrowser       不自动打开浏览器
#>
param(
    [int]$Port = 17530,
    [switch]$SnapshotOnly,
    [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'
$script:Dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:ActivePort = 0

# ===================== 常见开发 / 服务端口 =====================
$script:DevPorts = @{
    3000  = 'Node.js / React / Next.js 开发服务'
    3001  = 'Node.js 备用开发端口'
    4200  = 'Angular 开发服务'
    5000  = 'Flask / ASP.NET 开发服务'
    5173  = 'Vite 前端开发服务'
    5500  = 'VSCode Live Server'
    8000  = '常见本地 HTTP / 开发服务'
    8080  = 'Tomcat / 通用 HTTP 备用端口'
    8081  = 'HTTP 备用端口 / Nexus'
    8088  = 'HTTP 备用端口'
    8888  = 'Jupyter Notebook / 其他 Web 服务'
    9000  = 'PHP-FPM / 其他服务'
    9090  = 'Prometheus 等监控服务'
    3306  = 'MySQL 数据库'
    3307  = 'MySQL 备用端口'
    6379  = 'Redis 缓存'
    5432  = 'PostgreSQL 数据库'
    1433  = 'SQL Server 数据库'
    1521  = 'Oracle 数据库'
    27017 = 'MongoDB 数据库'
    11211 = 'Memcached 缓存'
    5672  = 'RabbitMQ 消息队列'
    15672 = 'RabbitMQ 管理后台'
    2181  = 'ZooKeeper'
    8848  = 'Nacos 配置中心'
    9200  = 'Elasticsearch HTTP'
    9300  = 'Elasticsearch 节点通信'
    9092  = 'Kafka 消息队列'
    8086  = 'InfluxDB 时序数据库'
    2375  = 'Docker API'
    6443  = 'Kubernetes API Server'
    7001  = 'WebLogic'
    1099  = 'Java JMX 远程监控'
}

# ===================== 进程用途知识库（键为进程名小写） =====================
$script:AppInfo = @{
    'svchost' = @{
        cat = '系统服务'
        purpose = 'Windows 系统服务宿主进程（一个进程承载多项系统服务）'
        ports = @{
            '135'  = 'RPC 远程过程调用（系统基础服务，局域网内常见）'
            '5040' = 'Windows 系统组件监听端口'
            '7680' = '传递优化（Windows 更新 P2P 分发）'
            '5353' = 'mDNS 多播 DNS 响应（局域网设备发现）'
            '5355' = 'LLMNR 本地链路多播名称解析'
            '53'   = 'DNS 客户端缓存服务 (Dnscache)'
            '67'   = 'DHCP 服务端/中继'
            '68'   = 'DHCP 客户端（自动获取 IP）'
            '123'  = 'Windows 时间同步服务 (W32Time)'
            '500'  = 'IPSec / IKE 密钥交换（VPN 相关）'
            '4500' = 'IPSec NAT-T（VPN 相关）'
            '1900' = 'SSDP 简单服务发现（UPnP 设备发现）'
        }
        dyn = @(49152, 65535, 'RPC 动态端口（系统服务临时分配）')
    }
    'system' = @{
        cat = '系统服务'
        purpose = 'Windows 系统内核与网络基础组件'
        ports = @{
            '139'   = 'NetBIOS 会话服务（局域网文件/打印共享）'
            '137'   = 'NetBIOS 名称服务（局域网共享）'
            '138'   = 'NetBIOS 数据报服务（局域网共享浏览）'
            '445'   = 'SMB 文件共享服务（局域网共享/打印机）'
            '13508' = 'Hyper-V / WSL 虚拟网卡上的系统服务'
        }
    }
    'vmms' = @{
        cat = '虚拟化'
        purpose = 'Hyper-V 虚拟机管理服务'
        ports = @{ '2179' = 'Hyper-V 虚拟机控制台连接 (VMConnect)' }
    }
    'qq' = @{
        cat = '通信社交'
        purpose = 'QQ 客户端本机内部服务'
        ports = @{ '4001' = 'QQ 客户端内部通信端口（登录/消息/文件传输）' }
        dyn = @(1024, 65535, 'QQ 客户端内部通信端口（登录/消息/文件传输）')
    }
    'qqex' = @{
        cat = '通信社交'
        purpose = 'QQ 扩展组件 / 辅助进程'
    }
    'verge-mihomo' = @{
        cat = '代理工具'
        purpose = 'Clash Verge 代理内核 (mihomo)'
        ports = @{ '7897' = '混合代理端口（HTTP/SOCKS5，浏览器和系统代理流量经此转发）' }
    }
    'clash-verge' = @{
        cat = '代理工具'
        purpose = 'Clash Verge 图形界面进程'
        ports = @{ '50773' = 'Clash Verge 内部通信/控制端口（仅本机访问）' }
    }
    'clodopprint32' = @{
        cat = '打印控件'
        purpose = 'C-Lodop 云打印控件本地服务（网页通过它调用本地打印机）'
        ports = @{
            '8000'  = 'C-Lodop 网页打印 HTTP 服务（网页调用本地打印机）'
            '8443'  = 'C-Lodop 网页打印 HTTPS 服务'
            '9200'  = 'C-Lodop 打印服务端口（网页打印控件）'
            '18000' = 'C-Lodop 打印服务备用端口'
        }
    }
    'gcubridge' = @{
        cat = '自动化工具'
        purpose = '豆包电脑操作桥接服务（桌面 / 浏览器自动化）'
        ports = @{ '13688' = '本机自动化控制桥接端口（仅本机访问）' }
    }
    'androwssvr' = @{
        cat = '自动化工具'
        purpose = 'Androws 安卓相关后台服务'
        ports = @{ '5283' = '本机服务端口（安卓设备 / 模拟器通信）' }
    }
    'doubao' = @{
        cat = '通信社交'
        purpose = '豆包桌面客户端'
        ports = @{
            '5353' = 'mDNS 设备发现（本地网络发现）'
        }
        dyn = @(1024, 65535, '豆包客户端本机通信端口（消息推送 / 多开协调）')
    }
    'wegame' = @{
        cat = '游戏平台'
        purpose = 'WeGame 游戏平台网络组件'
        dyn = @(1024, 65535, 'UDP 通信端口（游戏下载 / P2P / 语音加速）')
    }
    'aki_helper_main' = @{
        cat = '其他'
        purpose = '未知助手类程序（非系统组件）'
        dyn = @(1024, 65535, '用途未知的监听端口，建议右键“打开文件所在位置”核实程序来源')
    }
    'nvcontainer' = @{
        cat = '显卡服务'
        purpose = 'NVIDIA 显卡容器服务'
        ports = @{
            '10010' = 'NVIDIA GPU 服务本机通信'
            '10012' = 'NVIDIA GPU 服务本机通信'
            '65517' = 'NVIDIA 服务本机通信'
        }
    }
    'nvidia overlay' = @{
        cat = '显卡服务'
        purpose = 'NVIDIA 游戏内覆盖层 (ShadowPlay)'
        ports = @{ '10011' = 'NVIDIA 覆盖层本机通信（录屏 / 性能悬浮窗）' }
    }
    'spoolsv' = @{
        cat = '系统服务'
        purpose = '打印后台处理程序 (Print Spooler)'
        ports = @{ '49668' = 'RPC 动态端口（打印服务）' }
    }
    'lsass' = @{
        cat = '系统服务'
        purpose = '本地安全机构认证服务 (LSASS)'
        ports = @{ '49664' = 'RPC 动态端口（安全认证）' }
    }
    'wininit' = @{
        cat = '系统服务'
        purpose = 'Windows 启动服务'
        ports = @{ '49665' = 'RPC 动态端口（系统启动服务）' }
    }
    'services' = @{
        cat = '系统服务'
        purpose = '服务控制管理器'
        ports = @{ '49671' = 'RPC 动态端口（服务管理）' }
    }
    'lsm' = @{
        cat = '系统服务'
        purpose = '本地会话管理器'
    }
    'winlogon' = @{
        cat = '系统服务'
        purpose = 'Windows 登录进程'
    }
}

# ===================== 固定应用（系统 / 内置服务，不提供改端口） =====================
$script:FixedProcs = @(
    'svchost', 'system', 'lsass', 'wininit', 'services', 'spoolsv', 'smss', 'winlogon', 'csrss', 'dwm',
    'fontdrvhost', 'searchhost', 'searchindexer', 'textinputhost', 'runtimebroker', 'sihost', 'ctfmon',
    'taskhostw', 'dllhost', 'conhost', 'lsm', 'msmpeng', 'nissrv', 'wudfhost', 'dasHost',
    'vmms', 'nvcontainer', 'nvidia overlay', 'gcubridge', 'clodopprint32', 'qq', 'qqex', 'doubao',
    'wegame', 'aki_helper_main', 'androwssvr', 'clash-verge', 'verge-mihomo', 'mihomo', 'explorer'
)
$script:FixedCats = @('系统服务', '虚拟化', '显卡服务', '打印控件', '通信社交', '游戏平台', '自动化工具', '代理工具')

function Test-FixedApp {
    param([string]$Proc, [string]$Cat)
    if ($script:FixedProcs -contains $Proc.ToLower()) { return $true }
    if ($script:FixedCats -contains $Cat) { return $true }
    return $false
}

function Get-PortPurpose {
    param([string]$Proc, [int]$Port, [string]$Proto)
    $key = $Proc.ToLower()
    if ($script:AppInfo.ContainsKey($key)) {
        $info = $script:AppInfo[$key]
        $pk = "$Port"
        if ($info.ports -and $info.ports.ContainsKey($pk)) {
            return @{ purpose = $info.ports[$pk]; cat = $info.cat }
        }
        if ($info.dyn -and $Port -ge $info.dyn[0] -and $Port -le $info.dyn[1]) {
            return @{ purpose = $info.dyn[2]; cat = $info.cat }
        }
        if (-not $info.ports -and -not $info.dyn) {
            return @{ purpose = ($info.purpose + ' 的关联端口'); cat = $info.cat }
        }
        return @{ purpose = $info.purpose; cat = $info.cat }
    }
    if ($script:DevPorts.ContainsKey($Port)) {
        return @{ purpose = ("常见开发端口：" + $script:DevPorts[$Port]); cat = '开发服务' }
    }
    return @{ purpose = '未收录的进程，建议核对可执行文件路径确认来源'; cat = '其他' }
}

function Get-PortSnapshot {
    $stamp = Get-Date
    $records = @{}
    $procCache = @{}

    function Resolve-Proc([int]$procId) {
        if ($procCache.ContainsKey($procId)) { return $procCache[$procId] }
        $name = '已退出进程'; $path = ''; $desc = ''
        try {
            $gp = Get-Process -Id $procId -ErrorAction Stop
            $name = $gp.ProcessName
            try { $path = $gp.Path; if (-not $path) { $path = '' } } catch { }
            try { $desc = $gp.Description; if (-not $desc) { $desc = '' } } catch { }
        } catch { }
        $meta = @{ name = $name; path = $path; desc = $desc }
        $procCache[$procId] = $meta
        return $meta
    }

    function Add-Record([string]$proto, [int]$port, [int]$procId, [string]$addr) {
        $key = "$proto|$port|$procId"
        if (-not $records.ContainsKey($key)) {
            $meta = Resolve-Proc $procId
            $info = Get-PortPurpose -Proc $meta.name -Port $port -Proto $proto
            $records[$key] = [ordered]@{
                proto       = $proto
                port        = $port
                pid         = $procId
                proc        = $meta.name
                path        = $meta.path
                desc        = $meta.desc
                purpose     = $info.purpose
                cat         = $info.cat
                addresses   = @()
                scope       = ''
                dev         = $false
                established = 0
                fixed       = $false
                manageable  = $false
                cmdline     = ''
            }
        }
        if ($records[$key].addresses -notcontains $addr) {
            $records[$key].addresses += $addr
        }
    }

    foreach ($c in (Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue)) {
        Add-Record 'TCP' $c.LocalPort $c.OwningProcess $c.LocalAddress
    }
    foreach ($u in (Get-NetUDPEndpoint -ErrorAction SilentlyContinue)) {
        Add-Record 'UDP' $u.LocalPort $u.OwningProcess $u.LocalAddress
    }

    # 各进程当前已建立的 TCP 连接数
    $est = @{}
    foreach ($c in (Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue)) {
        $k = $c.OwningProcess
        if ($est.ContainsKey($k)) { $est[$k]++ } else { $est[$k] = 1 }
    }

    foreach ($r in $records.Values) {
        $allLoop = $true
        foreach ($a in $r.addresses) {
            if ($a -notmatch '^(127\.|::1$|0:0:0:0:0:0:0:1$)') { $allLoop = $false; break }
        }
        if ($allLoop) {
            $r.scope = '仅本机'
        } elseif ($r.addresses -contains '0.0.0.0' -or $r.addresses -contains '::') {
            $r.scope = '所有网卡'
        } else {
            $r.scope = '指定网卡'
        }
        $r.dev = ($r.cat -eq '开发服务') -or ($r.purpose -match '开发')
        if ($est.ContainsKey($r.pid)) { $r.established = $est[$r.pid] }

        # 本工具自身的服务端口（HttpListener 由 HTTP.sys 代持，进程可能显示为 System）
        if (($r.pid -eq $PID) -or ($r.port -eq $script:ActivePort -and $r.proto -eq 'TCP')) {
            $r.proc = '端口检测工具'
            $r.purpose = '本端口检测工具（当前实时页面服务）'
            $r.cat = '自动化工具'
            $r.fixed = $true
            $r.manageable = $false
            continue
        }
        $r.fixed = Test-FixedApp -Proc $r.proc -Cat $r.cat
        $r.manageable = -not $r.fixed
        if ($r.manageable) {
            try {
                $c = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId=$($r.pid)" -ErrorAction Stop
                if ($c -and $c.CommandLine) { $r.cmdline = [string]$c.CommandLine }
            } catch { }
        }
    }

    $items = @($records.Values | Sort-Object { $_.port }, { $_.proc })
    $tcpCount = @($items | Where-Object { $_.proto -eq 'TCP' }).Count
    $udpCount = @($items | Where-Object { $_.proto -eq 'UDP' }).Count
    $names = @{}
    foreach ($it in $items) { $names[$it.proc] = 1 }
    $appCount = $names.Count

    return [ordered]@{
        time      = $stamp.ToString('yyyy-MM-dd HH:mm:ss')
        host      = $env:COMPUTERNAME
        tcpCount  = $tcpCount
        udpCount  = $udpCount
        appCount  = $appCount
        items     = $items
    }
}

function ConvertTo-JsonText($obj) {
    return ($obj | ConvertTo-Json -Depth 6 -Compress)
}

# ===================== 端口操作：修复（释放端口）/ 改端口号 =====================
function Test-PortInUse {
    param([int]$P)
    if (Get-NetTCPConnection -LocalPort $P -State Listen -ErrorAction SilentlyContinue) { return $true }
    if (Get-NetUDPEndpoint -LocalPort $P -ErrorAction SilentlyContinue) { return $true }
    return $false
}

function Invoke-FixPort {
    param([string]$PidStr)
    $targetPid = 0
    if (-not [int]::TryParse($PidStr, [ref]$targetPid)) { return [ordered]@{ ok = $false; msg = 'PID 参数无效' } }
    if ($targetPid -le 4) { return [ordered]@{ ok = $false; msg = '系统内核进程不允许结束' } }
    if ($targetPid -eq $PID) { return [ordered]@{ ok = $false; msg = '不能结束端口检测工具自身' } }
    $gp = Get-Process -Id $targetPid -ErrorAction SilentlyContinue
    if (-not $gp) { return [ordered]@{ ok = $false; msg = '进程已不存在，端口应该已经释放，请刷新' } }
    $name = $gp.ProcessName
    if (Test-FixedApp -Proc $name -Cat '') { return [ordered]@{ ok = $false; msg = "「$name」是固定应用（系统或内置服务），不允许结束或改端口" } }
    try {
        Stop-Process -Id $targetPid -Force -ErrorAction Stop
        Start-Sleep -Milliseconds 500
        if (Get-Process -Id $targetPid -ErrorAction SilentlyContinue) {
            return [ordered]@{ ok = $false; msg = "结束进程 $name（PID $targetPid）失败，可能需要管理员权限" }
        }
        return [ordered]@{ ok = $true; msg = "已结束进程 $name（PID $targetPid），其占用的端口已释放" }
    } catch {
        return [ordered]@{ ok = $false; msg = ("结束进程失败：" + $_.Exception.Message) }
    }
}

function Invoke-ChangePort {
    param([string]$PidStr, [string]$OldPortStr, [string]$NewPortStr)
    $targetPid = 0; $oldPort = 0; $newPort = 0
    if (-not [int]::TryParse($PidStr, [ref]$targetPid) -or -not [int]::TryParse($OldPortStr, [ref]$oldPort) -or -not [int]::TryParse($NewPortStr, [ref]$newPort)) {
        return [ordered]@{ ok = $false; msg = '参数无效' }
    }
    if ($newPort -lt 1024 -or $newPort -gt 65535) { return [ordered]@{ ok = $false; msg = '新端口必须在 1024 ~ 65535 之间' } }
    if ($newPort -eq $oldPort) { return [ordered]@{ ok = $false; msg = '新端口和原端口相同' } }
    if ($targetPid -le 4 -or $targetPid -eq $PID) { return [ordered]@{ ok = $false; msg = '该进程不允许改端口' } }
    $gp = Get-Process -Id $targetPid -ErrorAction SilentlyContinue
    if (-not $gp) { return [ordered]@{ ok = $false; msg = '进程已不存在，请刷新页面' } }
    $name = $gp.ProcessName
    if (Test-FixedApp -Proc $name -Cat '') { return [ordered]@{ ok = $false; msg = "「$name」是固定应用（系统或内置服务），不提供改端口功能" } }
    if (Test-PortInUse -P $newPort) { return [ordered]@{ ok = $false; msg = "新端口 $newPort 已被占用，请换一个端口" } }

    $cmdline = ''; $exe = ''
    try {
        $c = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId=$targetPid" -ErrorAction Stop
        if ($c) { $cmdline = [string]$c.CommandLine; $exe = [string]$c.ExecutablePath }
    } catch { }
    if (-not $exe) { try { $exe = $gp.Path } catch { } }
    if (-not $cmdline) { return [ordered]@{ ok = $false; msg = "无法读取 $name（PID $targetPid）的启动命令，可能权限不足，无法自动改端口" } }

    $pattern = '(?<!\d)' + $oldPort + '(?!\d)'
    if ($cmdline -notmatch $pattern) {
        return [ordered]@{ ok = $false; msg = "启动命令中没有找到端口号 $oldPort，无法自动修改。启动命令：$cmdline —— 请到程序配置文件里手动改端口后重启。" }
    }
    $newCmd = [regex]::Replace($cmdline, $pattern, "$newPort")

    function Split-Cmd([string]$line) {
        $t = $line.Trim()
        if ($t.StartsWith('"')) {
            $end = $t.IndexOf('"', 1)
            if ($end -gt 0) { return @{ exe = $t.Substring(1, $end - 1); args = $t.Substring($end + 1).Trim() } }
        }
        $sp = $t.IndexOf(' ')
        if ($sp -lt 0) { return @{ exe = $t; args = '' } }
        return @{ exe = $t.Substring(0, $sp); args = $t.Substring($sp + 1).Trim() }
    }
    $orig = Split-Cmd $cmdline
    $next = Split-Cmd $newCmd
    if (-not $exe) { $exe = $orig.exe }
    if (-not (Test-Path -LiteralPath $exe)) { return [ordered]@{ ok = $false; msg = "找不到可执行文件：$exe" } }

    try {
        Stop-Process -Id $targetPid -Force -ErrorAction Stop
        Start-Sleep -Milliseconds 700
        $wd = Split-Path -Parent $exe
        if ($next.args) {
            Start-Process -FilePath $exe -ArgumentList $next.args -WorkingDirectory $wd -ErrorAction Stop
        } else {
            Start-Process -FilePath $exe -WorkingDirectory $wd -ErrorAction Stop
        }
    } catch {
        return [ordered]@{ ok = $false; msg = ("重启进程失败：" + $_.Exception.Message) }
    }

    # 最多等 5 秒确认新端口开始监听
    for ($i = 0; $i -lt 25; $i++) {
        Start-Sleep -Milliseconds 200
        if (Get-NetTCPConnection -LocalPort $newPort -State Listen -ErrorAction SilentlyContinue) {
            return [ordered]@{ ok = $true; msg = "已将 $name 改到新端口 $newPort 并重启成功" }
        }
    }
    return [ordered]@{ ok = $false; msg = "已按新端口 $newPort 重启 $name，但 5 秒内未检测到该端口开始监听。可能是程序依赖原来的工作目录，或启动失败，请检查该程序窗口/日志后手动处理。" }
}

# ===================== 页面模板 =====================
$script:HtmlTemplate = @'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>本机端口检测</title>
<style>
  :root{
    --bg:#0b1020; --panel:#121a2e; --panel2:#0f1628; --line:#1f2a44;
    --text:#e6edf7; --muted:#8b9bb4; --accent:#22d3ee; --green:#34d399;
    --orange:#fb923c; --red:#f87171; --purple:#a78bfa; --blue:#60a5fa;
  }
  *{box-sizing:border-box;margin:0;padding:0}
  body{
    font-family:"Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans SC",system-ui,-apple-system,sans-serif;
    color:var(--text); min-height:100vh;
    background:
      radial-gradient(900px 500px at 10% -10%, rgba(34,211,238,.14), transparent 60%),
      radial-gradient(800px 500px at 100% 0%, rgba(167,139,250,.12), transparent 60%),
      var(--bg);
  }
  .wrap{max-width:1280px;margin:0 auto;padding:26px 22px 60px}
  header{display:flex;flex-wrap:wrap;gap:16px;align-items:flex-end;justify-content:space-between;margin-bottom:22px}
  h1{font-size:26px;letter-spacing:1px;display:flex;align-items:center;gap:10px}
  h1 .dot{width:12px;height:12px;border-radius:50%;background:var(--accent);box-shadow:0 0 16px var(--accent)}
  .sub{color:var(--muted);font-size:13px;margin-top:6px}
  .head-right{display:flex;flex-wrap:wrap;align-items:center;gap:10px}
  .pill{display:inline-flex;align-items:center;gap:6px;font-size:12px;padding:5px 12px;border-radius:999px;border:1px solid var(--line);background:var(--panel);color:var(--muted)}
  .pill .led{width:7px;height:7px;border-radius:50%;background:var(--muted)}
  .pill.live .led{background:var(--green);box-shadow:0 0 8px var(--green);animation:blink 1.6s infinite}
  @keyframes blink{50%{opacity:.35}}
  .btn{cursor:pointer;border:1px solid var(--line);background:var(--panel);color:var(--text);font-size:13px;padding:6px 14px;border-radius:8px;font-family:inherit;transition:.15s}
  .btn:hover{border-color:var(--accent);color:var(--accent)}
  .btn.on{border-color:var(--green);color:var(--green)}
  .stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:14px;margin-bottom:18px}
  .stat{background:linear-gradient(160deg,var(--panel),var(--panel2));border:1px solid var(--line);border-radius:14px;padding:16px 18px;position:relative;overflow:hidden}
  .stat::after{content:"";position:absolute;right:-20px;top:-20px;width:70px;height:70px;border-radius:50%;background:rgba(34,211,238,.08)}
  .stat .k{font-size:12px;color:var(--muted);margin-bottom:8px}
  .stat .v{font-size:30px;font-weight:700;font-variant-numeric:tabular-nums}
  .stat:nth-child(2) .v{color:var(--purple)}
  .stat:nth-child(3) .v{color:var(--blue)}
  .stat:nth-child(4) .v{color:var(--orange)}
  .toolbar{display:flex;flex-wrap:wrap;gap:10px;align-items:center;margin-bottom:18px;background:var(--panel);border:1px solid var(--line);border-radius:14px;padding:12px 14px}
  .search{flex:1 1 240px;display:flex;align-items:center;gap:8px;background:var(--panel2);border:1px solid var(--line);border-radius:9px;padding:6px 12px}
  .search input{flex:1;background:transparent;border:none;outline:none;color:var(--text);font-size:14px;font-family:inherit;padding:4px 0}
  .search input::placeholder{color:#5b6b84}
  .chips{display:flex;flex-wrap:wrap;gap:8px}
  .chip{cursor:pointer;font-size:12.5px;padding:5px 13px;border-radius:999px;border:1px solid var(--line);color:var(--muted);background:var(--panel2);transition:.15s;user-select:none}
  .chip:hover{color:var(--text);border-color:#33456b}
  .chip.active{background:rgba(34,211,238,.14);border-color:var(--accent);color:var(--accent)}
  .seg{display:flex;border:1px solid var(--line);border-radius:9px;overflow:hidden}
  .seg span{cursor:pointer;font-size:12.5px;padding:6px 13px;color:var(--muted);background:var(--panel2);user-select:none}
  .seg span.active{background:rgba(34,211,238,.14);color:var(--accent)}
  .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(360px,1fr));gap:14px}
  .card{background:linear-gradient(165deg,var(--panel),var(--panel2));border:1px solid var(--line);border-radius:14px;overflow:hidden;transition:.15s}
  .card:hover{border-color:#2e4166;transform:translateY(-2px);box-shadow:0 10px 26px rgba(0,0,0,.35)}
  .card-head{display:flex;align-items:center;gap:12px;padding:14px 16px;border-bottom:1px solid rgba(31,42,68,.75)}
  .avatar{width:38px;height:38px;border-radius:10px;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:17px;color:#0b1020;flex:none}
  .app-name{font-size:15px;font-weight:600;display:flex;align-items:center;flex-wrap:wrap;gap:7px}
  .pid{font-size:11px;color:var(--muted);font-weight:400;background:rgba(139,155,180,.12);padding:1px 7px;border-radius:999px}
  .cat{font-size:12px;margin-top:3px}
  .count{margin-left:auto;font-size:12px;color:var(--muted);white-space:nowrap}
  .rows{padding:6px 8px 10px}
  .row{display:grid;grid-template-columns:62px 1fr;gap:10px;padding:8px 8px;border-radius:9px}
  .row:hover{background:rgba(34,211,238,.05)}
  .port{font-family:Consolas,"JetBrains Mono",monospace;font-size:18px;font-weight:700;color:var(--accent);text-align:right;font-variant-numeric:tabular-nums}
  .tags{display:flex;flex-wrap:wrap;gap:5px;margin-bottom:4px}
  .tag{font-size:10.5px;padding:1px 7px;border-radius:4px;border:1px solid transparent;line-height:1.6}
  .tag.tcp{color:#7dd3fc;background:rgba(14,165,233,.14);border-color:rgba(14,165,233,.3)}
  .tag.udp{color:#f0abfc;background:rgba(192,132,252,.14);border-color:rgba(192,132,252,.3)}
  .tag.scope{color:#a7b3c8;background:rgba(139,155,180,.12);border-color:rgba(139,155,180,.2)}
  .tag.scope.open{color:#fbbf24;background:rgba(251,191,36,.1);border-color:rgba(251,191,36,.28)}
  .tag.dev{color:#34d399;background:rgba(52,211,153,.12);border-color:rgba(52,211,153,.3)}
  .purpose{font-size:13px;color:#cbd5e1;line-height:1.55}
  .addr{font-family:Consolas,monospace;font-size:11px;color:#6b7c96;margin-top:3px}
  .table-wrap{background:var(--panel);border:1px solid var(--line);border-radius:14px;overflow:hidden}
  table{width:100%;border-collapse:collapse;font-size:13px}
  th{text-align:left;color:var(--muted);font-weight:500;font-size:12px;padding:12px 14px;border-bottom:1px solid var(--line);background:var(--panel2);white-space:nowrap}
  td{padding:10px 14px;border-bottom:1px solid rgba(31,42,68,.55);vertical-align:top}
  tr:last-child td{border-bottom:none}
  tbody tr:hover{background:rgba(34,211,238,.045)}
  td.port{text-align:left;font-size:15px}
  .empty{text-align:center;color:var(--muted);padding:60px 0;font-size:14px}
  .tip{margin-top:26px;color:#5b6b84;font-size:12px;line-height:1.8}
  .actions{display:flex;flex-wrap:wrap;gap:8px;margin-top:9px;align-items:center}
  .btn-act{cursor:pointer;font-size:12px;padding:4px 12px;border-radius:7px;border:1px solid var(--line);background:var(--panel2);color:var(--text);font-family:inherit;transition:.15s}
  .btn-act:hover{transform:translateY(-1px)}
  .btn-act.fix{color:#fbbf24;border-color:rgba(251,191,36,.35)}
  .btn-act.fix:hover{background:rgba(251,191,36,.12);border-color:#fbbf24}
  .btn-act.port{color:var(--accent);border-color:rgba(34,211,238,.35)}
  .btn-act.port:hover{background:rgba(34,211,238,.12);border-color:var(--accent)}
  .lock{font-size:11.5px;color:#64748b}
  .modal-mask{position:fixed;inset:0;background:rgba(3,7,18,.72);backdrop-filter:blur(3px);display:flex;align-items:center;justify-content:center;z-index:60;padding:16px}
  .modal-mask[hidden]{display:none}
  .modal{width:min(470px,100%);background:linear-gradient(170deg,#16203a,#0f1628);border:1px solid #2b3a5c;border-radius:16px;padding:22px 22px 18px;box-shadow:0 24px 60px rgba(0,0,0,.55)}
  .modal h3{font-size:17px;margin-bottom:12px}
  .modal .mbody{font-size:13px;color:#cbd5e1;line-height:1.85}
  .modal .mbody b{color:#fff}
  .modal .cmd{margin-top:10px;font-family:Consolas,"JetBrains Mono",monospace;font-size:11.5px;color:#8b9bb4;background:rgba(15,22,40,.9);border:1px solid var(--line);border-radius:8px;padding:8px 10px;word-break:break-all;max-height:96px;overflow:auto}
  .modal input{width:100%;margin-top:10px;padding:9px 12px;border-radius:9px;border:1px solid var(--line);background:var(--panel2);color:var(--text);font-size:15px;font-family:Consolas,monospace;outline:none}
  .modal input:focus{border-color:var(--accent)}
  .modal .merr{color:#f87171;font-size:12.5px;margin-top:8px;min-height:18px}
  .modal .foot{display:flex;justify-content:flex-end;gap:10px;margin-top:12px}
  .btn.danger{border-color:rgba(248,113,113,.55);color:#f87171}
  .btn.danger:hover{background:rgba(248,113,113,.12);color:#fca5a5;border-color:#f87171}
  .btn.confirm{border-color:rgba(34,211,238,.55);color:var(--accent)}
  .btn:disabled{opacity:.45;cursor:not-allowed}
  #toast{position:fixed;top:18px;left:50%;transform:translate(-50%,-20px);max-width:min(540px,92vw);padding:12px 18px;border-radius:10px;background:#16203a;border:1px solid var(--line);color:var(--text);font-size:13px;line-height:1.6;box-shadow:0 12px 30px rgba(0,0,0,.5);opacity:0;pointer-events:none;transition:.25s;z-index:80}
  #toast.show{opacity:1;transform:translate(-50%,0)}
  #toast.ok{border-color:rgba(52,211,153,.55)}
  #toast.err{border-color:rgba(248,113,113,.6)}
  @media (max-width:600px){ .grid{grid-template-columns:1fr} .wrap{padding:16px 12px 40px} h1{font-size:21px} }
</style>
</head>
<body>
<div class="wrap">
  <header>
    <div>
      <h1><span class="dot"></span>本机端口检测</h1>
      <div class="sub">主机 <span id="host">-</span> · 上次扫描 <span id="time">-</span></div>
    </div>
    <div class="head-right">
      <span class="pill" id="livePill"><span class="led"></span><span id="liveText">离线快照</span></span>
      <button class="btn on" id="autoBtn" title="每 3 秒自动刷新一次">自动刷新：开</button>
      <button class="btn" id="refreshBtn">立即刷新</button>
    </div>
  </header>

  <section class="stats">
    <div class="stat"><div class="k">TCP 监听端口</div><div class="v" id="stTcp">0</div></div>
    <div class="stat"><div class="k">UDP 端口</div><div class="v" id="stUdp">0</div></div>
    <div class="stat"><div class="k">涉及进程</div><div class="v" id="stApp">0</div></div>
    <div class="stat"><div class="k">命中常见开发端口</div><div class="v" id="stDev">0</div></div>
  </section>

  <section class="toolbar">
    <div class="search">
      <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="#8b9bb4" stroke-width="2"><circle cx="11" cy="11" r="7"/><line x1="21" y1="21" x2="16.5" y2="16.5"/></svg>
      <input id="q" placeholder="搜索端口号、进程名或用途，例如 8080 / QQ / 代理">
    </div>
    <div class="chips" id="chips">
      <span class="chip active" data-f="all">全部</span>
      <span class="chip" data-f="tcp">TCP</span>
      <span class="chip" data-f="udp">UDP</span>
      <span class="chip" data-f="open">对外监听</span>
      <span class="chip" data-f="dev">开发端口</span>
    </div>
    <div class="seg">
      <span class="active" data-v="app">按应用</span>
      <span data-v="port">按端口</span>
    </div>
  </section>

  <section id="content"></section>

  <div class="tip">
    · 端口用途基于进程名与常见端口号自动推断，仅供参考；未知进程请按表中 PID 在任务管理器中核实。<br>
    · “对外监听”指监听 0.0.0.0 / :: 或具体网卡地址（局域网内其他设备可访问），仅本机回环 (127.0.0.1) 的端口不会暴露到网络。<br>
    · 「修复问题」= 结束占用端口的用户进程以释放端口；「改端口」= 结束该进程并把启动命令里的端口号替换成新端口后重新启动。系统服务等<b>固定应用</b>不提供这两个操作，仅展示。
  </div>
</div>

<div class="modal-mask" id="modalMask" hidden><div class="modal" id="modalBox"></div></div>
<div id="toast"></div>

<script>
const INITIAL = __INITIAL_JSON__;
const state = { data: INITIAL, view: 'app', filter: 'all', q: '', auto: true, live: false, loading: false };

const CAT_COLORS = {
  '系统服务': '#60a5fa', '虚拟化': '#38bdf8', '通信社交': '#f472b6', '代理工具': '#a78bfa',
  '打印控件': '#2dd4bf', '游戏平台': '#fb923c', '显卡服务': '#4ade80', '自动化工具': '#facc15',
  '开发服务': '#34d399', '其他': '#94a3b8'
};
const AVATAR_COLORS = ['#22d3ee','#a78bfa','#f472b6','#fb923c','#34d399','#60a5fa','#facc15','#2dd4bf','#f87171'];

function catColor(cat){ return CAT_COLORS[cat] || '#94a3b8'; }
function avatarColor(name){
  let h = 0;
  for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) >>> 0;
  return AVATAR_COLORS[h % AVATAR_COLORS.length];
}
function esc(s){
  return String(s == null ? '' : s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
}

function matches(item){
  const f = state.filter, q = state.q.trim().toLowerCase();
  if (f === 'tcp' && item.proto !== 'TCP') return false;
  if (f === 'udp' && item.proto !== 'UDP') return false;
  if (f === 'open' && item.scope === '仅本机') return false;
  if (f === 'dev' && !item.dev) return false;
  if (q) {
    const hay = (item.port + ' ' + item.proto + ' ' + item.proc + ' ' + item.purpose + ' ' + item.cat + ' ' + item.pid).toLowerCase();
    if (!hay.includes(q)) return false;
  }
  return true;
}

function actionHtml(it){
  if (!it.manageable) return '<div class="actions"><span class="lock">🔒 固定应用 · 仅查看</span></div>';
  if (!state.live) return '<div class="actions"><span class="lock">离线快照 · 启动实时模式后可操作</span></div>';
  const key = it.proto + '|' + it.port + '|' + it.pid;
  return '<div class="actions">' +
    '<button class="btn-act fix" data-act="fix" data-key="' + key + '">修复问题</button>' +
    (it.proto === 'TCP' ? '<button class="btn-act port" data-act="chport" data-key="' + key + '">改端口</button>' : '') +
  '</div>';
}

function rowHtml(it){
  const scopeCls = it.scope === '仅本机' ? 'scope' : 'scope open';
  const devTag = it.dev ? '<span class="tag dev">开发端口</span>' : '';
  const est = it.established > 0 ? '<div class="addr">已建立连接：' + it.established + ' 条</div>' : '';
  return '<div class="row">' +
    '<div class="port">' + it.port + '</div>' +
    '<div class="meta">' +
      '<div class="tags"><span class="tag ' + it.proto.toLowerCase() + '">' + it.proto + '</span>' +
        '<span class="tag ' + scopeCls + '">' + esc(it.scope) + '</span>' + devTag + '</div>' +
      '<div class="purpose">' + esc(it.purpose) + '</div>' +
      '<div class="addr">' + esc(it.addresses.join('  ')) + '</div>' + est + actionHtml(it) +
    '</div>' +
  '</div>';
}

function renderAppView(list){
  const groups = new Map();
  for (const it of list) {
    const key = it.proc + '#' + it.pid;
    if (!groups.has(key)) groups.set(key, { proc: it.proc, pid: it.pid, cat: it.cat, items: [] });
    groups.get(key).items.push(it);
  }
  const arr = Array.from(groups.values()).sort((a, b) => b.items.length - a.items.length || a.proc.localeCompare(b.proc));
  if (!arr.length) return '<div class="empty">没有匹配的端口</div>';
  return '<div class="grid">' + arr.map(g => {
    const color = catColor(g.cat);
    const av = avatarColor(g.proc);
    const names = g.items.map(i => i.proc);
    return '<div class="card">' +
      '<div class="card-head">' +
        '<div class="avatar" style="background:' + av + '">' + esc((g.proc[0] || '?').toUpperCase()) + '</div>' +
        '<div><div class="app-name">' + esc(g.proc) + '<span class="pid">PID ' + g.pid + '</span></div>' +
        '<div class="cat" style="color:' + color + '">' + esc(g.cat) + '</div></div>' +
        '<div class="count">' + g.items.length + ' 个端口</div>' +
      '</div>\n' + g.items.map(rowHtml).join('') + '</div>';
  }).join('') + '</div>';
}

function renderPortView(list){
  if (!list.length) return '<div class="empty">没有匹配的端口</div>';
  const rows = list.slice().sort((a, b) => a.port - b.port || a.proto.localeCompare(b.proto)).map(it => {
    const scopeCls = it.scope === '仅本机' ? 'scope' : 'scope open';
    return '<tr>' +
      '<td class="port">' + it.port + '</td>' +
      '<td><span class="tag ' + it.proto.toLowerCase() + '">' + it.proto + '</span></td>' +
      '<td>' + esc(it.proc) + '<div class="addr">PID ' + it.pid + '</div></td>' +
      '<td>' + esc(it.purpose) + '<div class="addr">' + esc(it.addresses.join('  ')) + '</div></td>' +
      '<td><span class="tag ' + scopeCls + '">' + esc(it.scope) + '</span>' + (it.dev ? ' <span class="tag dev">开发端口</span>' : '') + '</td>' +
    '</tr>';
  }).join('');
  return '<div class="table-wrap"><table><thead><tr><th>端口</th><th>协议</th><th>应用 / PID</th><th>用途说明 / 监听地址</th><th>暴露范围</th></tr></thead><tbody>' + rows + '</tbody></table></div>';
}

function render(){
  const d = state.data;
  document.getElementById('host').textContent = d.host || '-';
  document.getElementById('time').textContent = d.time || '-';
  document.getElementById('stTcp').textContent = d.tcpCount;
  document.getElementById('stUdp').textContent = d.udpCount;
  document.getElementById('stApp').textContent = d.appCount;
  document.getElementById('stDev').textContent = d.items.filter(i => i.dev).length;
  const list = d.items.filter(matches);
  document.getElementById('content').innerHTML = state.view === 'app' ? renderAppView(list) : renderPortView(list);
}

async function refresh(showLoading){
  if (!state.live) { location.reload(); return; }
  if (state.loading) return;
  state.loading = true;
  if (showLoading) { document.getElementById('liveText').textContent = '扫描中…'; }
  try {
    const res = await fetch('/api/ports', { cache: 'no-store' });
    if (res.ok) { state.data = await res.json(); render(); }
  } catch (e) { /* 忽略瞬时失败，下个周期重试 */ }
  state.loading = false;
  updateLiveUI();
}

function updateLiveUI(){
  const pill = document.getElementById('livePill');
  const txt = document.getElementById('liveText');
  if (state.live) { pill.classList.add('live'); txt.textContent = state.auto ? '实时 · 每 3 秒刷新' : '实时 · 手动刷新'; }
  else { pill.classList.remove('live'); txt.textContent = '离线快照'; }
  const btn = document.getElementById('autoBtn');
  btn.classList.toggle('on', state.auto);
  btn.textContent = '自动刷新：' + (state.auto ? '开' : '关');
}

document.getElementById('chips').addEventListener('click', e => {
  const chip = e.target.closest('.chip'); if (!chip) return;
  document.querySelectorAll('#chips .chip').forEach(c => c.classList.remove('active'));
  chip.classList.add('active');
  state.filter = chip.dataset.f; render();
});
document.querySelector('.seg').addEventListener('click', e => {
  const s = e.target.closest('span'); if (!s) return;
  document.querySelectorAll('.seg span').forEach(x => x.classList.remove('active'));
  s.classList.add('active');
  state.view = s.dataset.v; render();
});
document.getElementById('q').addEventListener('input', e => { state.q = e.target.value; render(); });
document.getElementById('refreshBtn').addEventListener('click', () => refresh(true));
document.getElementById('autoBtn').addEventListener('click', () => {
  state.auto = !state.auto; updateLiveUI();
});

/* ========== 端口操作：修复 / 改端口 ========== */
const maskEl = document.getElementById('modalMask');
const boxEl = document.getElementById('modalBox');
const toastEl = document.getElementById('toast');
let toastTimer = null;

function showToast(msg, ok){
  toastEl.textContent = msg;
  toastEl.className = 'show ' + (ok ? 'ok' : 'err');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { toastEl.className = ''; }, ok ? 3500 : 7000);
}
function closeModal(){ maskEl.hidden = true; boxEl.innerHTML = ''; }
function findItem(key){
  return state.data.items.find(i => (i.proto + '|' + i.port + '|' + i.pid) === key);
}

function openFixModal(it){
  boxEl.innerHTML =
    '<h3>修复问题 · 释放端口</h3>' +
    '<div class="mbody">将<b>强制结束</b>占用端口 <b>' + it.port + '</b>（' + it.proto + '）的进程 <b>' + esc(it.proc) + '</b>（PID ' + it.pid + '），从而释放该端口。<br>' +
    '该进程里未保存的数据会丢失，确定继续吗？</div>' +
    '<div class="foot"><button class="btn" id="mCancel">取消</button><button class="btn danger" id="mOk">确认结束并释放</button></div>';
  maskEl.hidden = false;
  const okBtn = document.getElementById('mOk');
  document.getElementById('mCancel').onclick = closeModal;
  okBtn.onclick = async () => {
    okBtn.disabled = true; okBtn.textContent = '处理中…';
    try {
      const r = await fetch('/api/fix?pid=' + it.pid, { method: 'POST' });
      const res = await r.json();
      closeModal(); showToast(res.msg, res.ok); refresh(true);
    } catch (e) { okBtn.disabled = false; okBtn.textContent = '确认结束并释放'; showToast('请求失败：' + e, false); }
  };
}

function openChangeModal(it){
  let suggest = it.port + 1;
  if (suggest > 65535) suggest = 3000;
  const cmdHtml = it.cmdline ? '<div class="cmd">启动命令：' + esc(it.cmdline) + '</div>' : '<div class="cmd">未读到启动命令，可能无法自动改端口</div>';
  boxEl.innerHTML =
    '<h3>改端口号 · ' + esc(it.proc) + '</h3>' +
    '<div class="mbody">当前端口：<b>' + it.port + '</b>（PID ' + it.pid + '）<br>' +
    '工具会结束原进程，把启动命令里的端口号换成新端口后<b>重新启动</b>它。未保存的数据会丢失；若启动命令里没有端口号则无法自动修改。' + cmdHtml +
    '<input id="newPortInput" type="number" min="1024" max="65535" value="' + suggest + '" placeholder="输入 1024 ~ 65535 的新端口">' +
    '<div class="merr" id="mErr"></div></div>' +
    '<div class="foot"><button class="btn" id="mCancel">取消</button><button class="btn confirm" id="mOk">确认改端口并重启</button></div>';
  maskEl.hidden = false;
  const inp = document.getElementById('newPortInput');
  const err = document.getElementById('mErr');
  const okBtn = document.getElementById('mOk');
  document.getElementById('mCancel').onclick = closeModal;
  inp.focus(); inp.select();
  okBtn.onclick = async () => {
    const v = parseInt(inp.value, 10);
    if (!(v >= 1024 && v <= 65535)) { err.textContent = '端口必须是 1024 ~ 65535 之间的整数'; return; }
    if (v === it.port) { err.textContent = '新端口不能和原端口相同'; return; }
    okBtn.disabled = true; okBtn.textContent = '处理中…'; err.textContent = '';
    try {
      const r = await fetch('/api/changeport?pid=' + it.pid + '&port=' + it.port + '&newport=' + v, { method: 'POST' });
      const res = await r.json();
      closeModal(); showToast(res.msg, res.ok); refresh(true);
    } catch (e) { okBtn.disabled = false; okBtn.textContent = '确认改端口并重启'; err.textContent = '请求失败：' + e; }
  };
}

document.getElementById('content').addEventListener('click', e => {
  const btn = e.target.closest('button[data-act]');
  if (!btn) return;
  const it = findItem(btn.dataset.key);
  if (!it) return;
  if (btn.dataset.act === 'fix') openFixModal(it);
  else if (btn.dataset.act === 'chport') openChangeModal(it);
});
maskEl.addEventListener('click', e => { if (e.target === maskEl) closeModal(); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && !maskEl.hidden) closeModal(); });

if (location.protocol === 'http:' || location.protocol === 'https:') {
  state.live = true;
  state.auto = true;
  setInterval(() => { if (state.auto) refresh(false); }, 3000);
} else {
  state.live = false;
  state.auto = false;
}
updateLiveUI();
render();
</script>
</body>
</html>
'@

function Build-Html($snapshot) {
    $json = ConvertTo-JsonText $snapshot
    return $script:HtmlTemplate.Replace('__INITIAL_JSON__', $json)
}

function Write-Utf8File([string]$path, [string]$text) {
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($path, $text, $enc)
}

# ===================== 主流程 =====================
$reportPath = Join-Path $script:Dir '端口报告.html'

if ($SnapshotOnly) {
    $snap = Get-PortSnapshot
    Write-Utf8File $reportPath (Build-Html $snap)
    Write-Host "[OK] 已生成离线快照：$reportPath"
    if (-not $NoBrowser) { Start-Process $reportPath }
    return
}

# 尝试启动本地实时服务（默认端口被占用时自动顺延）
$listener = $null
for ($offset = 0; $offset -le 20; $offset++) {
    $tryPort = $Port + $offset
    try {
        $tryListener = New-Object System.Net.HttpListener
        $tryListener.Prefixes.Add("http://localhost:$tryPort/")
        $tryListener.Start()
        $listener = $tryListener
        $Port = $tryPort
        $script:ActivePort = $tryPort
        break
    } catch {
        try { if ($tryListener) { $tryListener.Close() } } catch { }
    }
}

if (-not $listener) {
    Write-Host '[提示] 本地实时服务启动失败，改用离线快照模式。'
    $snap = Get-PortSnapshot
    Write-Utf8File $reportPath (Build-Html $snap)
    Write-Host "[OK] 已生成：$reportPath"
    if (-not $NoBrowser) { Start-Process $reportPath }
    return
}

$url = "http://localhost:$Port/"
Write-Host ''
Write-Host '=============================================='
Write-Host '  本机端口检测 · 已启动'
Write-Host "  实时页面：$url"
Write-Host '  页面每 3 秒自动刷新，关闭本窗口即停止'
Write-Host '=============================================='

if (-not $NoBrowser) { Start-Process $url }

try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        $path = $ctx.Request.Url.AbsolutePath
        try {
            if ($path -eq '/api/ports') {
                $snap = Get-PortSnapshot
                Write-Utf8File $reportPath (Build-Html $snap)
                $bytes = [System.Text.Encoding]::UTF8.GetBytes((ConvertTo-JsonText $snap))
                $ctx.Response.ContentType = 'application/json; charset=utf-8'
            } elseif ($path -eq '/api/fix' -and $ctx.Request.HttpMethod -eq 'POST') {
                $res = Invoke-FixPort -PidStr ([string]$ctx.Request.QueryString['pid'])
                $bytes = [System.Text.Encoding]::UTF8.GetBytes((ConvertTo-JsonText $res))
                $ctx.Response.ContentType = 'application/json; charset=utf-8'
            } elseif ($path -eq '/api/changeport' -and $ctx.Request.HttpMethod -eq 'POST') {
                $res = Invoke-ChangePort -PidStr ([string]$ctx.Request.QueryString['pid']) -OldPortStr ([string]$ctx.Request.QueryString['port']) -NewPortStr ([string]$ctx.Request.QueryString['newport'])
                $bytes = [System.Text.Encoding]::UTF8.GetBytes((ConvertTo-JsonText $res))
                $ctx.Response.ContentType = 'application/json; charset=utf-8'
            } elseif ($path -eq '/' -or $path -eq '/index.html') {
                $snap = Get-PortSnapshot
                $bytes = [System.Text.Encoding]::UTF8.GetBytes((Build-Html $snap))
                $ctx.Response.ContentType = 'text/html; charset=utf-8'
            } else {
                $ctx.Response.StatusCode = 404
                $bytes = [System.Text.Encoding]::UTF8.GetBytes('Not Found')
                $ctx.Response.ContentType = 'text/plain; charset=utf-8'
            }
            $ctx.Response.Headers['Cache-Control'] = 'no-store'
            $ctx.Response.ContentLength64 = $bytes.Length
            $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        } catch {
            # 单次请求出错不影响服务继续运行
        } finally {
            try { $ctx.Response.Close() } catch { }
        }
    }
} finally {
    try { $listener.Stop(); $listener.Close() } catch { }
}