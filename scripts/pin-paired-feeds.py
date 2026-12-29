#!/usr/bin/env python3
"""pin-paired-feeds.py — 以内核 WFO ABI 为事实来源，自动求解并固定配套的 rtl9617c feeds commit。

根因与目的
----------
内核侧 struct rtl9617c_wfo_host_ops 由 upstream-immortalwrt 合并决定；
feed 侧 rtl9617c-wfo 是 crysister/rtl9617c-wfo 仓库，由
crysister/rtl9617c-packages 通过 gitlink（submodule）指向特定 commit。
两边各自跟随移动分支（;main / 镜像 HEAD）时，任一方先升级都会造成
"半边升级"：编译数小时后在 wfo.c 报 'struct ... has no member named ...'。

本脚本从内核头解析 host_ops 成员，从 rtl9617c-wfo 的提交历史中由新到旧
找出最新兼容的 wfo commit，再从 rtl9617c-packages 历史中找出指向该
wfo commit 的最新提交，把 feeds.conf.default 中的 rtl9617c /
rtl9617c_toys 从 ;main 固定为 ^<40-char-sha>。
内核与 feeds 因此锁定在同一个 master 提交中，构成原子单元：
  - feed 先升 ABI、内核尚未跟进 → 自动停在最后一个兼容 commit，不会编译失败；
  - 内核合并新 ABI             → 下次同步自动前进到配套的新 feed commit；
  - 构建永远使用确定性的 commit 组合，可复现。

数据源
------
  --source git    本地裸镜像（daily-sync-build.sh 使用，不依赖 GitHub）
  --source github GitHub API（线上 sync-upstream.yml 使用）

用法
----
  python3 scripts/pin-paired-feeds.py --source git --mirror-dir ~/rtl9617c/mirrors \
      --tree ~/rtl9617c/firmware
  python3 scripts/pin-paired-feeds.py --source github --tree .
"""

import argparse
import base64
import glob
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

PACKAGES_REPO = "crysister/rtl9617c-packages"
WFO_REPO = "crysister/rtl9617c-wfo"
TOYS_REPO = "crysister/rtl9617c-toys"
HDR_REL = "target/linux/rtl9617c/files-6.18/include/linux/rtl9617c-wfo.h"
UA = "pin-paired-feeds/2.0"


def die(msg):
    print("::error::%s" % msg, file=sys.stderr)
    sys.exit(1)


def http_get(url, token=None, as_json=False):
    headers = {"User-Agent": UA, "Accept": "application/vnd.github+json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    last = None
    for attempt in range(3):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=30) as r:
                data = r.read().decode("utf-8", "replace")
            return json.loads(data) if as_json else data
        except Exception as e:
            last = e
            if isinstance(e, urllib.error.HTTPError) and e.code == 404:
                return None
            time.sleep(1 + attempt)
    raise last


class Source:
    def __init__(self, args, tree):
        self.source = args.source
        self.mirror = os.path.expanduser(args.mirror_dir) if args.mirror_dir else None
        self.tree = tree
        self.token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
        self._wfo_gitdir = self._find_wfo_gitdir()
        self._cache = {}

    def _find_wfo_gitdir(self):
        if self.source != "git":
            return None
        cand = os.path.join(self.mirror, "rtl9617c-wfo.git")
        if os.path.isfile(os.path.join(cand, "HEAD")):
            return cand
        cand = os.path.join(self.tree, "feeds/rtl9617c/.git/modules/rtl9617c-wfo")
        if os.path.isfile(os.path.join(cand, "HEAD")):
            return cand
        die("未找到 rtl9617c-wfo 仓库镜像（可在 03-mirror.sh 添加 rtl9617c-wfo 镜像）")

    def _git(self, gitdir, *args, optional=False):
        try:
            return subprocess.check_output(["git", "--git-dir=%s" % gitdir] + list(args),
                                           text=True, stderr=subprocess.DEVNULL)
        except subprocess.CalledProcessError:
            if optional:
                return None
            raise

    def packages_commits(self, limit):
        if self.source == "git":
            out = self._git(os.path.join(self.mirror, "rtl9617c-packages.git"),
                            "log", "-%d" % limit, "--format=%H")
            return [x.strip() for x in out.splitlines() if re.fullmatch(r"[0-9a-f]{40}", x.strip())]
        data = http_get("https://api.github.com/repos/%s/commits?per_page=%d" % (PACKAGES_REPO, limit),
                        self.token, as_json=True)
        return [c["sha"] for c in data if re.fullmatch(r"[0-9a-f]{40}", c["sha"])]

    def packages_wfo_gitlink(self, pkg_sha):
        if pkg_sha in self._cache:
            return self._cache[pkg_sha]
        if self.source == "git":
            out = self._git(os.path.join(self.mirror, "rtl9617c-packages.git"),
                            "ls-tree", pkg_sha, "rtl9617c-wfo")
            m = re.search(r"160000 commit ([0-9a-f]{40})\s+rtl9617c-wfo", out)
            sha = m.group(1) if m else None
        else:
            d = http_get("https://api.github.com/repos/%s/contents/rtl9617c-wfo?ref=%s"
                         % (PACKAGES_REPO, pkg_sha), self.token, as_json=True)
            sha = d.get("sha") if d and d.get("type") == "submodule" else None
        self._cache[pkg_sha] = sha
        return sha

    def wfo_file(self, wfo_sha, path):
        key = ("wfo", wfo_sha, path)
        if key in self._cache:
            return self._cache[key]
        if self.source == "git":
            txt = self._git(self._wfo_gitdir, "show", "%s:%s" % (wfo_sha, path), optional=True)
            if txt is None:
                # 本地 wfo 镜像为 shallow（scripts/feeds 检出常见情况）时，
                # 回退到 GitHub API 按 commit 取文件（api.github.com 通常可达）。
                d = http_get("https://api.github.com/repos/%s/contents/%s?ref=%s"
                             % (WFO_REPO, path, wfo_sha), self.token, as_json=True)
                if d and d.get("encoding") == "base64" and d.get("content"):
                    txt = base64.b64decode(d["content"]).decode("utf-8", "replace")
        else:
            txt = http_get("https://raw.githubusercontent.com/%s/%s/%s" % (WFO_REPO, wfo_sha, path),
                           self.token)
        self._cache[key] = txt
        return txt

    def toys_head(self):
        if self.source == "git":
            return self._git(os.path.join(self.mirror, "rtl9617c-toys.git"), "rev-parse", "HEAD").strip()
        d = http_get("https://api.github.com/repos/%s/commits/main" % TOYS_REPO, self.token, as_json=True)
        return d["sha"]


def parse_header(tree):
    hdr = os.path.join(tree, HDR_REL)
    if not os.path.isfile(hdr):
        die("未找到内核头文件: %s" % hdr)
    s = open(hdr, encoding="utf-8", errors="replace").read()
    m = re.search(r"struct rtl9617c_wfo_host_ops\s*\{(.*?)\n\};", s, re.S)
    if not m:
        die("内核头中未找到 struct rtl9617c_wfo_host_ops")
    body = m.group(1)
    members = set(re.findall(r"\(\*(\w+)\)\s*\(", body))
    members |= set(re.findall(r"^\s*(\w+)\s*;", body, re.M))
    abi_m = re.search(r"#define\s+RTL9617C_WFO_ABI_VERSION\s+(0x[0-9a-fA-F]+U?)", s)
    if not abi_m:
        die("内核头中未找到 RTL9617C_WFO_ABI_VERSION")
    abi = int(abi_m.group(1).rstrip("Uu"), 16)
    return abi, members


def kernel_patch_requirements(tree):
    uses = set()
    min_abi = 0
    for f in sorted(glob.glob(os.path.join(tree, "package/kernel/mac80211/patches/rtl/*wfo*.patch"))):
        txt = open(f, encoding="utf-8", errors="replace").read()
        uses |= set(re.findall(r"^\+\s*\.(\w+)\s*=\s*rtw89_wfo_host_", txt, re.M))
        for v in re.findall(r"RTL9617C_WFO_ABI_VERSION\s*[<]=?\s*(0x[0-9a-fA-F]+U?)", txt):
            min_abi = max(min_abi, int(v.rstrip("Uu"), 16))
    return uses, min_abi


def check_wfo_compatible(src, wfo_sha, members, abi):
    """返回 (ok, used_count, release, reason)。"""
    if not wfo_sha or not re.fullmatch(r"[0-9a-f]{40}", wfo_sha):
        return False, 0, "?", "rtl9617c-wfo gitlink 缺失或无效"
    wfo = src.wfo_file(wfo_sha, "kmod/wfo.c")
    if wfo is None:
        return False, 0, "?", "wfo 仓库缺少 %s (commit %s)" % ("kmod/wfo.c", wfo_sha[:12])
    used = set(re.findall(r"host_ops->(\w+)", wfo))
    missing = sorted(used - members)
    mk = src.wfo_file(wfo_sha, "Makefile") or ""
    rel_m = re.search(r"^PKG_RELEASE\s*:=\s*(\S+)", mk, re.M)
    release = rel_m.group(1) if rel_m else "?"
    if missing:
        return False, len(used), release, "wfo.c 使用内核头缺失成员: %s" % ", ".join(missing)
    required = 0
    for v in re.findall(r"RTL9617C_WFO_ABI_VERSION\s*<\s*(0x[0-9a-fA-F]+U?)", wfo):
        required = max(required, int(v.rstrip("Uu"), 16))
    if required > abi:
        return False, len(used), release, "wfo 要求 ABI >= 0x%08x，内核为 0x%08x" % (required, abi)
    return True, len(used), release, ""


def update_feeds_conf(path, rtl_pin, toys_pin):
    s = open(path, encoding="utf-8").read()
    orig = s
    for name, pin in (("rtl9617c", rtl_pin), ("rtl9617c_toys", toys_pin)):
        pat = r"^(src-git\s+%s\s+\S+)(?:;[A-Za-z0-9_.-]+|\^[0-9a-f]{40})" % re.escape(name)
        s, n = re.subn(pat, lambda m: m.group(1) + "^" + pin, s, count=1, flags=re.M)
        if n != 1:
            die("feeds.conf.default 中未找到可替换的 src-git %s 行" % name)
    s = re.sub(
        r"^# Track rtl9617c-packages.*$",
        "# rtl9617c / rtl9617c_toys pin 由 scripts/pin-paired-feeds.py 根据内核 WFO ABI 自动求解并固定，请勿手动改回 ;main",
        s, count=1, flags=re.M,
    )
    if s != orig:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(s)
    return s != orig


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", choices=("git", "github"), required=True)
    ap.add_argument("--mirror-dir", default=os.path.expanduser("~/rtl9617c/mirrors"))
    ap.add_argument("--tree", default=".")
    ap.add_argument("--feeds-conf", default=None)
    ap.add_argument("--max-commits", type=int, default=100)
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    tree = os.path.abspath(os.path.expanduser(args.tree))
    feeds_conf = args.feeds_conf or os.path.join(tree, "feeds.conf.default")
    if not os.path.isfile(feeds_conf):
        die("未找到 %s" % feeds_conf)

    abi, members = parse_header(tree)
    patch_uses, patch_min_abi = kernel_patch_requirements(tree)
    if patch_min_abi > abi:
        die("内核补丁要求 ABI >= 0x%08x，但内核头为 0x%08x（内核半边合并）" % (patch_min_abi, abi))
    missing_patch = sorted(patch_uses - members)
    if missing_patch:
        die("内核 mac80211 补丁赋值但内核头缺失成员: %s" % ", ".join(missing_patch))
    print("内核 WFO ABI=0x%08x, host_ops 成员=%d, mac80211 补丁赋值=%d"
          % (abi, len(members), len(patch_uses)))

    src = Source(args, tree)
    pkg_commits = src.packages_commits(args.max_commits)
    if not pkg_commits:
        die("无法获取 rtl9617c-packages 提交历史")
    print("检查 rtl9617c-packages 最近 %d 个提交（经 rtl9617c-wfo gitlink 校验 ABI）..." % len(pkg_commits))

    chosen = None
    last_reason = ""
    for sha in pkg_commits:
        wfo_sha = src.packages_wfo_gitlink(sha)
        ok, used_cnt, release, reason = check_wfo_compatible(src, wfo_sha, members, abi)
        if ok:
            chosen = (sha, wfo_sha, used_cnt, release)
            break
        last_reason = "(packages=%s, wfo=%s): %s" % (sha[:12], (wfo_sha or "none")[:12], reason)
    if not chosen:
        die("最近 %d 个 rtl9617c-packages 提交均不兼容内核 ABI 0x%08x；最新提交 %s"
            % (len(pkg_commits), abi, last_reason))
    rtl_pin, wfo_sha, used_cnt, release = chosen
    toys_pin = src.toys_head()
    if not re.fullmatch(r"[0-9a-f]{40}", toys_pin):
        die("rtl9617c-toys HEAD 无效: %r" % toys_pin)
    print("配对结果: rtl9617c-packages=%s (wfo=%s r%s, 引用 %d 个 host_ops 成员), rtl9617c-toys=%s"
          % (rtl_pin[:12], wfo_sha[:12], release, used_cnt, toys_pin[:12]))

    old = open(feeds_conf, encoding="utf-8").read()
    changed = False
    if not args.dry_run:
        changed = update_feeds_conf(feeds_conf, rtl_pin, toys_pin)

    cur_rtl = re.search(r"^src-git\s+rtl9617c\s+\S+([;^][A-Za-z0-9_.-]*)$", old, re.M)
    cur_toys = re.search(r"^src-git\s+rtl9617c_toys\s+\S+([;^][A-Za-z0-9_.-]*)$", old, re.M)
    print("feeds.conf.default %s (rtl9617c: %s -> %s, rtl9617c_toys: %s -> %s)"
          % ("已更新" if changed else "无需变更",
             (cur_rtl.group(1)[:13] if cur_rtl else "?"), "^" + rtl_pin[:12],
             (cur_toys.group(1)[:13] if cur_toys else "?"), "^" + toys_pin[:12]))

    gh_out = os.environ.get("GITHUB_OUTPUT")
    if gh_out:
        with open(gh_out, "a", encoding="utf-8") as f:
            f.write("rtl_pin=%s\n" % rtl_pin)
            f.write("toys_pin=%s\n" % toys_pin)
            f.write("wfo_pin=%s\n" % wfo_sha)
            f.write("wfo_release=%s\n" % release)
            f.write("abi_version=0x%08x\n" % abi)
            f.write("changed=%s\n" % ("true" if changed else "false"))
    print("pins=" + json.dumps({"rtl9617c": rtl_pin, "rtl9617c_toys": toys_pin,
                                "wfo": wfo_sha, "wfo_release": release,
                                "abi": "0x%08x" % abi, "changed": changed}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
