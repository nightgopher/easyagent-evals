# Terminal-Bench 2.0 P1 基线子集（24 任务）

来源：`harbor datasets download terminal-bench@2.0`（89 任务全集，不入库，
见 `.gitignore`）。子集机器可读清单：[subset.txt](./subset.txt)。

## 选法

- **难度分层**：easy 全收（4）+ medium 12 + hard 8，比例贴近全集分布（4/55/30）。
- **类别覆盖**：debugging / file-operations / security / system-administration /
  software-engineering / data-processing / scientific-computing / model-training /
  mathematics，与全集 12 类对齐。
- **oracle 可判分**：全部任务自带确定性判分（tests/test.sh → reward.txt），无 LLM judge。
- **刻意排除**（预算与环境理由）：
  - 视觉输入类：`code-from-image`（glm-5.3-flash 文本模型不适用）
  - 大权重下载类：`gpt2-codegolf`、`torch-pipeline-parallelism`、`torch-tensor-parallelism`、
    `hf-model-inference`、`mteb-*`（数 GB 模型下载 + 时长不可控）
  - 强外网/长构建类：`install-windows-3.11`、`qemu-*`、`make-doom-for-mips`、`path-tracing*`
  - 重叠对：FEAL 两个密码分析只收 differential（避免同族任务重复计权）

## 基线模型

glm-5.3-flash（经 easygateway，2026-11-29 用户拍板）。注意网关直连别名
`glm-5.3-flash` 可能熔断，runner 默认用活别名 `easycode/glm-5.3-flash`；
对比阶段（P1-c）claude-code 走智谱 Anthropic 兼容端点同一模型，跑前探活。

## 运行

```bash
scripts/prepull-images.sh   # daocloud 预拉 + retag 基础镜像（不重启 docker daemon）
runner/run_baseline.sh      # 顺序跑 24 任务
```
