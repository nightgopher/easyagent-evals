# easyagent-evals

EasyAgent 评测体系（[nightgopher/easyagent#198](https://github.com/nightgopher/easyagent/issues/198) 的 L2 + L3 落地仓库）：
以 [Harbor](https://github.com/laude-institute/harbor)（Terminal-Bench 官方执行层）为执行框架，
实现 EasyAgent 的 agent adapter，跑通同模型下 easyagent vs 主流 harness 的可复现对比，
以及 EasyAgent 特有能力的专属任务集（压缩质量 / 权限合规 / 技能有效性）。

> L1（Go 端到端确定性回归）不在本仓库，见 easyagent 主仓库 `test/behaviors/`（P2）。

## 布局

```
src/easyagent_adapter/   Harbor BaseAgent 适配器（easyagent one-shot 接入）
tasks/                   自建任务（Harbor 任务格式：task.toml + instruction + environment + tests）
datasets/terminal-bench/ Terminal-Bench 公共子集清单（P1）
runner/                  对比编排脚本
scripts/                 二进制构建等辅助脚本
results/                 trial 输出落盘（趋势汇总在 P4 接入）
```

## 快速开始（冒烟）

```bash
cp .env.local.example .env.local   # 填写下方三项，文件已被 Git 忽略

# 1. 构建被测二进制（从 easyagent origin/main 干净 worktree 交叉编译）
scripts/build-agent-binary.sh arm64          # Apple Silicon docker；x86 评测机用 amd64

# 2. 跑冒烟任务
runner/run_smoke.sh
```

运行前，在 `.env.local` 里显式指定三个值。用自己的模型服务信息替换示例值。

```dotenv
EASYAGENT_EVAL_BASE_URL=https://api.example.com/v1
EASYAGENT_EVAL_MODEL=your-model-id
EASYAGENT_EVAL_API_KEY=your-evaluation-key
```

地址必须能从评测容器访问。容器里的 `localhost` 指向容器自身。若服务运行在宿主机，Docker Desktop 可使用 `host.docker.internal` 和实际端口。使用带命名空间的模型时，保留完整模型 ID。建议先执行冒烟测试，核对实际模型和结果，再开始批量评测。

结果在 `results/smoke-<时间戳>/`，reward 见各 trial 的 verifier 输出。

## Adapter 配置（环境变量）

| 变量 | 说明 | 默认 |
|---|---|---|
| `EASYAGENT_EVAL_BIN` | 本地 linux easyagent 二进制路径（upload 进容器） | 必填（或用 RELEASE_URL） |
| `EASYAGENT_EVAL_RELEASE_URL` | 二进制下载 URL（未设 BIN 时的安装方式） | — |
| `EASYAGENT_EVAL_BASE_URL` | 模型端点（OpenAI 兼容） | 请显式设置 |
| `EASYAGENT_EVAL_API_KEY` | 端点鉴权 key | 必填 |
| `EASYAGENT_EVAL_MODEL` | 模型名 | 脚本请显式设置，直接用 Harbor 时可从 `--model` 解析 |
| `EASYAGENT_EVAL_MAX_TURNS` | easyagent `max_turns` | 100 |
| `EASYAGENT_EVAL_TIMEOUT_SEC` | 单任务 agent 超时 | 1800 |

安全说明：API key 会写入容器内 `$HOME/.easyagent/eval.yaml`；评测容器一次性、
本地运行，不对外发布。对外/云端跑时改用短期凭证。

## 对比公平性约定

- 三个 harness（easyagent / claude-code / codex）指向**同一端点 + 同一模型名**；
  claude-code 的 Anthropic 协议入口兼容性待验证（P1 第一个核实项）。
- Terminal-Bench 任务自带 oracle 判分，不自建。
- 指标：pass rate / tokens / 花费 / 轮次 / 墙钟（tokens 与轮次依赖 easyagent
  `run -p --output json` 小 PR，见 easyagent 仓库）。

## 状态

- [x] P1-a adapter + 冒烟任务（2026-11-29 通过：reward 1.0，26s，coding 链经本地网关）
- [ ] P1-b Terminal-Bench 子集（20-30 任务）基线
- [ ] P1-c 多 harness 对比（claude-code / codex）
- [ ] P2 L1 Go 行为回归（easyagent 主仓库）
- [ ] P3 特性任务集（压缩 / 权限 / 技能）
- [ ] P4 周期对比 + 趋势

## 已知环境限制

- 本机 docker hub 直连被墙（`auth.docker.io` RST）：冒烟任务 Dockerfile 已改用
  daocloud 镜像源 + aliyun apt 源；跑 Terminal-Bench 官方任务集前需要 daemon 级
  registry mirror 或代理（涉及 OrbStack 配置与容器重启，待拍板）。
- 网关 `glm-5.3` 直连模型当前上游不可用（coding 链 fallback 正常顶住）；冒烟用
  `coding` 别名。P1 基线模型选型前先核实上游健康度。
