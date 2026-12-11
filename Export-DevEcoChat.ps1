#Requires -Version 5.1

<#
.SYNOPSIS
    自动扫描 DevEco Code（插件版）数据库，并把指定工作区的聊天记录导出为 Markdown。

.DESCRIPTION
    默认会：
      1. 扫描 %LOCALAPPDATA%\Huawei\DevEcoStudio*\deveco-code\v1\data 下的 *.db；
      2. 选择最近修改的数据库；
      3. 复制 db + wal + shm 到临时目录后只读分析（不碰原库）；
      4. 按工作区筛选会话，导出为 .md。

.PARAMETER Workspace
    要导出的工作区目录，例如 D:\MyApplication11。不填则配合 -List 只列出。

.PARAMETER SessionId
    只导出指定会话 ID（可选）。

.PARAMETER OutDir
    Markdown 输出目录，默认为脚本所在目录下的 exports 文件夹。

.PARAMETER DbPath
    手动指定 deveco-stable.db 路径。不填则自动扫描。

.PARAMETER All
    导出数据库里的全部会话（不按工作区过滤）。

.PARAMETER List
    只列出工作区/会话，不导出。

.PARAMETER NoTools
    不导出工具调用详情。

.PARAMETER NoReasoning
    不导出思考过程。

.PARAMETER MaxToolOutput
    单个工具输出最多保留多少字符，默认 4000。

.PARAMETER NoCopy
    直接读取指定 DbPath，不复制。仅在 DbPath 已经是一个安全副本时使用。

.PARAMETER KeepTemp
    保留临时目录，便于排查。

.EXAMPLE
    .\Export-DevEcoChat.ps1 -List

.EXAMPLE
    .\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11"

.EXAMPLE
    .\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11" -SessionId "ses_e01c329a6ffepopMt9Qrsq7Crh"

.EXAMPLE
    .\Export-DevEcoChat.ps1 -All -OutDir "D:\Backup\DevEcoChat"

.NOTES
    Version: 1.0.0
    Repository: https://github.com/SYNB6667789178/DevEcoChatExplorer
#>

[CmdletBinding()]
param(
    [string]$Workspace = "",
    [string]$SessionId = "",
    [string]$OutDir = "",
    [string]$DbPath = "",
    [switch]$All,
    [switch]$List,
    [switch]$NoTools,
    [switch]$NoReasoning,
    [int]$MaxToolOutput = 4000,
    [switch]$NoCopy,
    [switch]$KeepTemp
)

$ErrorActionPreference = "Stop"

if (-not $OutDir) {
    $OutDir = Join-Path $PSScriptRoot "exports"
}

# 控制台统一 UTF-8，避免中文乱码
try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [Console]::OutputEncoding = $utf8
    $OutputEncoding = $utf8
} catch { }
$env:PYTHONIOENCODING = "utf-8"
$env:PYTHONUTF8 = "1"

function Write-Step([string]$Text) {
    Write-Host "[*] $Text" -ForegroundColor Cyan
}

function Write-Ok([string]$Text) {
    Write-Host "[+] $Text" -ForegroundColor Green
}

function Write-Warn2([string]$Text) {
    Write-Host "[!] $Text" -ForegroundColor Yellow
}

# 扫描 DevEco Code 数据库
function Get-DevEcoDbCandidates {
    $result = New-Object System.Collections.Generic.List[object]
    $roots = @()
    if ($env:LOCALAPPDATA) { $roots += (Join-Path $env:LOCALAPPDATA "Huawei") }
    if ($env:APPDATA)      { $roots += (Join-Path $env:APPDATA "Huawei") }

    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $studioDirs = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "DevEcoStudio*" -or $_.Name -like "DevEco*" }

        foreach ($studio in $studioDirs) {
            $dataDir = Join-Path $studio.FullName "deveco-code\v1\data"
            if (-not (Test-Path -LiteralPath $dataDir)) { continue }

            $dbs = Get-ChildItem -LiteralPath $dataDir -File -Filter "*.db" -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notmatch "-(wal|shm)$" }

            foreach ($db in $dbs) {
                # 只保留看起来像 DevEco Code 主库的文件
                if ($db.Name -notmatch "deveco.*\.db$") { continue }
                $result.Add([pscustomobject]@{
                    Path     = $db.FullName
                    SizeMB   = [math]::Round($db.Length / 1MB, 1)
                    Modified = $db.LastWriteTime
                })
            }
        }
    }

    # 去重（按完整路径）
    $seen = @{}
    $unique = New-Object System.Collections.Generic.List[object]
    foreach ($item in $result) {
        $key = $item.Path.ToLowerInvariant()
        if (-not $seen.ContainsKey($key)) {
            $seen[$key] = $true
            $unique.Add($item)
        }
    }
    return $unique
}

# 选择数据库
if ($DbPath -and (Test-Path -LiteralPath $DbPath)) {
    $db = (Resolve-Path -LiteralPath $DbPath).Path
    Write-Step "使用指定数据库：$db"
} else {
    if ($DbPath) { Write-Warn2 "指定的 DbPath 不存在，改为自动扫描：$DbPath" }
    $candidates = @(Get-DevEcoDbCandidates)
    if ($candidates.Count -eq 0) {
        throw "没有找到 DevEco Code 数据库。请确认已安装 DevEco Studio 插件版并至少运行过一次，或使用 -DbPath 手动指定。"
    }

    Write-Step "找到 $($candidates.Count) 个 DevEco Code 数据库："
    $candidates | Sort-Object Modified -Descending | Format-Table Path, SizeMB, Modified -AutoSize | Out-String | Write-Host

    $db = ($candidates | Sort-Object Modified -Descending | Select-Object -First 1).Path
    Write-Step "使用最近修改的数据库：$db"
}

# 检查 Python
$pyExe = $null
$pyPrefixArgs = @()
if (Get-Command python -ErrorAction SilentlyContinue) {
    $pyExe = "python"
} elseif (Get-Command py -ErrorAction SilentlyContinue) {
    $pyExe = "py"
    $pyPrefixArgs = @("-3")
} else {
    throw "需要 Python 3 来读取 SQLite。请安装 Python 并确保 python 或 py 在 PATH 中。"
}

# 准备临时目录并复制数据库
$tempDir = Join-Path $env:TEMP ("deveco-export-" + [guid]::NewGuid().ToString("N"))
$workDb = $db
try {
    New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
    if (-not $NoCopy) {
        $workDb = Join-Path $tempDir (Split-Path -Leaf $db)

        Write-Step "复制数据库到临时目录（约 $([math]::Round((Get-Item -LiteralPath $db).Length / 1MB, 1)) MB）..."
        $copied = $false
        for ($attempt = 1; $attempt -le 3; $attempt++) {
            try {
                Copy-Item -LiteralPath $db -Destination $workDb -Force
                foreach ($suffix in @("-wal", "-shm")) {
                    $src = $db + $suffix
                    if (Test-Path -LiteralPath $src) {
                        Copy-Item -LiteralPath $src -Destination ($workDb + $suffix) -Force
                    }
                }
                $copied = $true
                break
            } catch {
                if ($attempt -eq 3) { throw }
                Start-Sleep -Milliseconds 800
            }
        }
        if (-not $copied) { throw "复制数据库失败。" }
        Write-Ok "副本已就绪：$workDb"
    } else {
        Write-Warn2 "已启用 -NoCopy，将直接读取：$workDb"
    }

    if (-not (Test-Path -LiteralPath $OutDir)) {
        New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
    }

    # 内嵌 Python：读 SQLite，生成 Markdown
    $pyCode = @'
import json
import os
import re
import sqlite3
import sys
from datetime import datetime

if hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:
        pass

DB = sys.argv[1]
WORKSPACE = sys.argv[2] if len(sys.argv) > 2 else ""
SESSION_ID = sys.argv[3] if len(sys.argv) > 3 else ""
OUT_DIR = sys.argv[4] if len(sys.argv) > 4 else "."
if WORKSPACE == "-":
    WORKSPACE = ""
if SESSION_ID == "-":
    SESSION_ID = ""
ALL = sys.argv[5] == "1" if len(sys.argv) > 5 else False
NO_TOOLS = sys.argv[6] == "1" if len(sys.argv) > 6 else False
NO_REASONING = sys.argv[7] == "1" if len(sys.argv) > 7 else False
MAX_TOOL_OUTPUT = int(sys.argv[8]) if len(sys.argv) > 8 else 4000
LIST_ONLY = sys.argv[9] == "1" if len(sys.argv) > 9 else False

ANSI_RE = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")

def clean_text(s):
    if not isinstance(s, str):
        return "" if s is None else str(s)
    return ANSI_RE.sub("", s)

def ts(ms):
    try:
        return datetime.fromtimestamp(ms / 1000).strftime("%Y-%m-%d %H:%M:%S")
    except Exception:
        return ""

def load_json(s):
    try:
        return json.loads(s)
    except Exception:
        return {}

def norm_path(p):
    if not p:
        return ""
    return p.replace("/", "\\").rstrip("\\").lower()

def table_cols(con, table):
    try:
        return [r[1] for r in con.execute("PRAGMA table_info(%s)" % table).fetchall()]
    except Exception:
        return []

def safe_name(s):
    s = clean_text(s).strip()
    s = re.sub(r'[\\/:*?"<>|\r\n\t]+', "_", s)
    s = re.sub(r"\s+", " ", s).strip(" .")
    if not s:
        s = "untitled"
    return s[:90]

def fence(text, lang=""):
    text = clean_text(text)
    marker = "````"
    while marker in text:
        marker += "`"
    return marker + lang + "\n" + text.rstrip() + "\n" + marker + "\n"

def render_part(p, no_tools, no_reasoning, max_tool_output):
    t = p.get("type")
    if t == "text":
        txt = clean_text(p.get("text") or "")
        if not txt.strip():
            return ""
        return txt.rstrip() + "\n"

    if t == "reasoning":
        if no_reasoning:
            return ""
        txt = clean_text(p.get("text") or "")
        if not txt.strip():
            return ""
        return "<details><summary>💭 思考过程</summary>\n\n" + txt.rstrip() + "\n\n</details>\n"

    if t == "tool":
        if no_tools:
            return ""
        tool = clean_text(p.get("tool") or "tool")
        state = p.get("state") or {}
        status = clean_text(state.get("status") or "")
        title = clean_text(state.get("title") or "")
        inp = state.get("input")
        out = state.get("output")

        parts = ["<details>", "<summary>🔧 %s%s%s</summary>" % (
            tool,
            (" · " + status) if status else "",
            (" · " + title) if title else "",
        ), ""]

        if inp is not None:
            try:
                inp_text = json.dumps(inp, ensure_ascii=False, indent=2)
            except Exception:
                inp_text = str(inp)
            parts.append("**输入**\n")
            parts.append(fence(inp_text, "json"))
            parts.append("")

        if out is not None:
            out_text = clean_text(out)
            original_len = len(out_text)
            if max_tool_output > 0 and original_len > max_tool_output:
                out_text = out_text[:max_tool_output] + "\n…（已截断，原长 %d 字符）" % original_len
            parts.append("**输出**\n")
            parts.append(fence(out_text))
            parts.append("")

        parts.append("</details>\n")
        return "\n".join(parts)

    if t == "compaction":
        auto = p.get("auto")
        tail = p.get("tail_start_id") or ""
        extra = "auto=%s" % ("true" if auto else "false")
        if tail:
            extra += "，tail_start_id=`%s`" % tail
        return "> 📦 上下文压缩点（%s）\n" % extra

    if t == "file":
        url = p.get("url") or p.get("filename") or ""
        return "📎 文件：`%s`\n" % clean_text(url)

    if t in ("step-start", "step-finish", "patch", "snapshot", "agent"):
        return ""

    return ""

def export_session(con, s, out_dir, no_tools, no_reasoning, max_tool_output):
    sid = s["id"]
    msgs = con.execute(
        "SELECT rowid, id, data, time_created FROM message WHERE session_id=? ORDER BY rowid",
        (sid,),
    ).fetchall()

    parts = con.execute(
        "SELECT rowid, message_id, data FROM part WHERE session_id=? ORDER BY rowid",
        (sid,),
    ).fetchall()

    by_msg = {}
    for _, mid, pdata in parts:
        by_msg.setdefault(mid, []).append(pdata)

    lines = []
    lines.append("# DevEco Code 对话导出\n")
    lines.append("- 工作区：`%s`" % clean_text(s.get("directory") or ""))
    lines.append("- 会话：%s" % clean_text(s.get("title") or "(无标题)"))
    lines.append("- 会话 ID：`%s`" % sid)
    lines.append("- 时间范围：%s ~ %s" % (ts(s.get("time_created") or 0), ts(s.get("time_updated") or 0)))
    lines.append("- 消息数：%d" % len(msgs))
    lines.append("- 导出时间：%s" % datetime.now().strftime("%Y-%m-%d %H:%M:%S"))
    lines.append("")
    lines.append("---")
    lines.append("")

    exported = 0
    for idx, (_, mid, mdata, mtc) in enumerate(msgs, 1):
        d = load_json(mdata)
        role = d.get("role") or "?"
        role_cn = {"user": "用户", "assistant": "助手"}.get(role, role)
        mode = d.get("mode")
        suffix = ""
        if mode == "compaction":
            suffix += " · 上下文压缩"
        if role == "assistant" and d.get("summary") is True:
            suffix += " · 总结"
        if d.get("error"):
            suffix += " · 错误"

        lines.append("## %d. %s · %s%s" % (idx, role_cn, ts(mtc), suffix))
        lines.append("")

        err = d.get("error")
        if isinstance(err, dict):
            err_name = clean_text(err.get("name") or "Error")
            err_data = err.get("data")
            err_msg = ""
            if isinstance(err_data, dict):
                err_msg = clean_text(err_data.get("message") or "")
            elif err_data:
                err_msg = clean_text(err_data)
            lines.append("> ⚠️ 错误：`%s` %s" % (err_name, err_msg))
            lines.append("")

        wrote = False
        for pdata in by_msg.get(mid, []):
            p = load_json(pdata)
            block = render_part(p, no_tools, no_reasoning, max_tool_output)
            if block:
                lines.append(block)
                lines.append("")
                wrote = True

        if not wrote:
            lines.append("> （此消息没有可显示的文本内容）")
            lines.append("")

        lines.append("---")
        lines.append("")
        exported += 1

    safe_title = safe_name(s.get("title") or "untitled")
    date_part = ts(s.get("time_created") or 0)[:10] or "unknown-date"
    base = "%s_%s_%s" % (date_part, safe_title, sid[:12])
    path = os.path.join(out_dir, base + ".md")
    n = 2
    while os.path.exists(path):
        path = os.path.join(out_dir, "%s_%d.md" % (base, n))
        n += 1

    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))

    return path, len(msgs)

def main():
    con = sqlite3.connect(DB)
    con.execute("PRAGMA busy_timeout = 5000")

    scols = table_cols(con, "session")
    if not scols:
        print("数据库里没有 session 表，可能不是 DevEco Code 主库。", file=sys.stderr)
        return 2

    def sc(name):
        return name if name in scols else ("NULL AS %s" % name)

    order = "time_updated" if "time_updated" in scols else ("time_created" if "time_created" in scols else "id")
    rows = con.execute(
        "SELECT id, %s, %s, %s, %s FROM session ORDER BY %s DESC" % (
            sc("title"), sc("directory"), sc("time_created"), sc("time_updated"), order
        )
    ).fetchall()

    sessions = []
    for sid, title, directory, tc, tu in rows:
        sessions.append({
            "id": sid,
            "title": title,
            "directory": directory,
            "time_created": tc,
            "time_updated": tu,
        })

    if LIST_ONLY and not WORKSPACE and not SESSION_ID and not ALL:
        groups = {}
        for s in sessions:
            key = s.get("directory") or "(无工作区)"
            groups.setdefault(key, []).append(s)
        print("=== DevEco Code 工作区与会话 ===")
        for directory in sorted(groups, key=lambda x: x.lower()):
            print("\n工作区：%s" % directory)
            for s in groups[directory]:
                print("  %s  %s  %s ~ %s" % (
                    s["id"],
                    s.get("title") or "(无标题)",
                    ts(s.get("time_created") or 0),
                    ts(s.get("time_updated") or 0),
                ))
        print("\n共 %d 个会话。" % len(sessions))
        return 0

    selected = []
    if SESSION_ID:
        selected = [s for s in sessions if s["id"] == SESSION_ID]
        if not selected:
            print("没有找到会话：%s" % SESSION_ID, file=sys.stderr)
            return 1
    elif ALL:
        selected = sessions
    elif WORKSPACE:
        target = norm_path(WORKSPACE)
        selected = [s for s in sessions if norm_path(s.get("directory")) == target]
        if not selected:
            print("没有找到工作区：%s" % WORKSPACE, file=sys.stderr)
            print("可用的工作区：", file=sys.stderr)
            for d in sorted({s.get("directory") or "(无工作区)" for s in sessions}):
                print("  %s" % d, file=sys.stderr)
            return 1
    else:
        print("请指定 -Workspace、-SessionId 或 -All；使用 -List 查看所有工作区。", file=sys.stderr)
        return 1

    os.makedirs(OUT_DIR, exist_ok=True)
    print("=== 开始导出 %d 个会话 -> %s ===" % (len(selected), OUT_DIR))
    total_msgs = 0
    for s in selected:
        path, n = export_session(con, s, OUT_DIR, NO_TOOLS, NO_REASONING, MAX_TOOL_OUTPUT)
        total_msgs += n
        print("[OK] %s  (%d 条消息) -> %s" % (s.get("title") or "(无标题)", n, path))
    print("=== 完成：%d 个会话，%d 条消息 ===" % (len(selected), total_msgs))
    return 0

if __name__ == "__main__":
    try:
        sys.exit(main())
    except BrokenPipeError:
        sys.exit(0)
    except Exception as e:
        print("导出失败：%s" % e, file=sys.stderr)
        import traceback
        traceback.print_exc()
        sys.exit(1)
'@

    $pyPath = Join-Path $tempDir "export_deveco.py"
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($pyPath, $pyCode, $utf8NoBom)

    $listFlag = if ($List) { "1" } else { "0" }
    $allFlag = if ($All) { "1" } else { "0" }
    $noToolsFlag = if ($NoTools) { "1" } else { "0" }
    $noReasoningFlag = if ($NoReasoning) { "1" } else { "0" }

    $workspaceArg = if ($Workspace) { $Workspace } else { "-" }
    $sessionArg = if ($SessionId) { $SessionId } else { "-" }

    $argList = @()
    $argList += $pyPrefixArgs
    $argList += @(
        $pyPath,
        $workDb,
        $workspaceArg,
        $sessionArg,
        $OutDir,
        $allFlag,
        $noToolsFlag,
        $noReasoningFlag,
        [string]$MaxToolOutput,
        $listFlag
    )

    Write-Step "开始读取：$workDb"
    & $pyExe @argList
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "操作失败，Python 退出码 $exitCode。"
    }
    if ($List) {
        Write-Ok "列表完成。"
    } else {
        Write-Ok "导出完成。输出目录：$OutDir"
    }
} finally {
    if ($tempDir -and (Test-Path -LiteralPath $tempDir)) {
        if ($KeepTemp) {
            Write-Warn2 "临时目录已保留：$tempDir"
        } else {
            Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
