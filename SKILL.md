---
name: sesam-genie-set-copy
description: 在 GeniE 模型之间复制命名集合（如 windSurface）并按名称校验成员。当用户要求把某个 set 复制到其他 .gnx 模型、批量创建集合或核对集合成员时使用。不用于几何重建、几何复制或载荷施加。
---

# GeniE 模型间复制命名集合（最短路径）

把一个已存在模型中的命名集合（如 `windSurface`、`panel`）按对象名称复制到其他 `.gnx` 模型。只做集合成员复制，不改几何、板名、拓扑、网格和工况。

## 最短路径（固定五步）

### 1. 取源集合的最终成员：读源模型 XML，不重放脚本

集合最终成员以 `.gnx` 内的 `modelData.xml` 为准。脚本里的 `add/remove` 重放会漏掉 `divide` 等操作自动继承进集合的新板。

```powershell
.\scripts\get_set_members.ps1 -Gnx <源模型.gnx> -SetName windSurface -Out members.txt
```

XML 中集合块形如：

```xml
<set name="windSurface">
  <concepts>
    <concept concept_ref="Pl3831" />
```

只截取 `<set name="X">` 到第一个 `</set>` 之间的 `concept_ref`。

### 2. 取目标模型的现有对象名

```powershell
.\scripts\get_object_names.ps1 -Gnx <目标模型.gnx> -Kind plate -Out plates.txt
```

- 板对象同时出现在 `<flat_plate name="Pl...">` 和 `<curved_shell name="Pl...">` 两种标签里，两个都必须扫，否则会把大量板误判为缺失。
- 梁对象用 `straight_beam` / `curved_beam`，`-Kind beam`。
- 只解析名称，不做任何几何查询。

### 3. 生成集合创建脚本（交集 + 缺失清单）

```powershell
.\scripts\make_create_set_js.ps1 -SetName windSurface -Members members.txt -Objects plates.txt -Out create_windSurface.js
```

脚本内容只包含目标模型中真实存在的名称：

```javascript
// Create set windSurface
windSurface = Set();
windSurface.add(Pl3831);
...
windSurface.name = "windSurface";
print("SET_CREATED members=2112");
```

缺失名称必须打印出来并在交付报告里列出，禁止为凑数加入不存在的对象，也禁止因此去导出几何做位置匹配。

### 4. 在本机临时目录的模型副本上执行并保存

不要直接改原目录模型。复制 `.gnx` 到本机临时工作目录，`GenieRuntime` 工作目录设为该临时目录。

```powershell
$rt = "D:\Program Files\DNV\GeniE V8.10-01\Program\GenieRuntime.exe"
Push-Location <工作目录>
& $rt --filename "<工作目录>\model.gnx" --com "<create_windSurface.js>" --save=true --exit *> apply.log
Pop-Location
```

每个模型约 60～70 秒（45 MB 模型，打开 + 建集合 + 保存）。必须串行：多个 `GenieRuntime` 进程并行会互相等待卡死。

### 5. 重开校验、回写、哈希核对

先校验临时副本：

```powershell
& $rt --filename "<工作目录>\model.gnx" --com "<脚本目录>\verify_set.js" --save=false --exit *> verify.log
```

`verify.log` 出现 `SET_FOUND count=N` 且逐行 `MEM|Pl...` 与期望成员完全一致（无缺失、无多余）后，再回写原目录：

```powershell
Copy-Item -LiteralPath "<工作目录>\model.gnx" -Destination "<原目录>\model.gnx" -Force
```

回写后对源副本和目标文件做 SHA256 比对，确认一致。最后从原目录再 `--save=false` 重开一次，确认 `SET_FOUND`。

## 关键限制与坑

- GeniE JScript 没有 `console`，用 `print()`；输出行带 `->` 前缀。
- GeniE JScript 不支持数组字面量，用 `new Array()`。
- 集合按变量名命名：`windSurface = Set()` 创建的就是 `windSurface`，再显式 `windSurface.name = "windSurface"` 兜底。
- 判断集合是否存在用遍历 `ModelObjects` + `supportsType(typeSet)`，没有 `GetSet`。
- 源脚本 `LDMC_genie.js` 是重放日志，不要当最终状态；也不要在项目目录里删除或覆盖它，它不是本次操作的 sidecar。
- `--save=true` 会重写整个 `.gnx`，文件字节变化正常；内容差异应只有新增集合。报告时用板数/梁数对比证明未动其他内容。
- 各变体模型板名可能有 6～20 个差异（局部划分不同），缺失名称直接跳过并报告，不做几何匹配、不做几何复制。
- 临时目录只回写 `.gnx`，`GenieRuntime` 生成的 `.js`、`.meta`、`structure/`、`gravityAnalysis1/` 留在临时目录，不复制回项目。

## 验收与报告

最低验收项：

- 每个模型进程退出码 0，日志无错误。
- 重开 `--save=false` 返回 `SET_FOUND`，成员数与期望一致。
- 成员逐名比对：缺失只允许是步骤 3 报告的目标模型不存在名称，extra 必须为 0。
- 板数、梁数与操作前一致；集合数只增加 1。
- 回写前后 SHA256 一致。

报告必须包含：每个模型的集合成员数、缺失名称清单、实测每步耗时、模型板数/梁数对比、回写哈希结果。

## 脚本

| 脚本 | 用途 |
|---|---|
| `scripts/get_set_members.ps1` | 从 `.gnx` 的 `modelData.xml` 提取指定集合成员 |
| `scripts/get_object_names.ps1` | 从 `.gnx` 提取板或梁名称清单 |
| `scripts/make_create_set_js.ps1` | 按交集生成 GeniE 建集合脚本并输出缺失清单 |
| `scripts/verify_set.js` | GeniE 重开校验，输出 SET_FOUND/MEM 行 |
