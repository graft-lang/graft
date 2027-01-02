# std

[English](README.md) | 简体中文

内置于 [Graft](https://github.com/graft-lang/graft) 的标准库。

`std` 随 `graft_cli` 一同分发，无需写入 `moon.mod`。在 `graft.pkg` 的 `uses` 中直接声明（如 `"graft-lang/std/tuple"` 或 `"graft-lang/std/elab"`）即可使用。更高层的宏与库位于 [`graft-lang/x`](https://github.com/graft-lang/x)。

## 包列表

| 包 | 说明 |
| --- | --- |
| [`tuple`](tuple/README.md) | 位置元组、具名元组、结构体与行类型互转、编译期类型判等 |
| [`elab`](elab/README.md) | 纯 MoonBit 编写 Graft 宏的 SDK |
| `elab/schema` | 声明式属性校验与 LSP 补全/悬停支持 |
| `elab/parse` | 宏输入 token 流解析辅助 |
| `elab/testing` | 用于 `moon test` 下给宏写单元测试的辅助与断言 |

## 构建与测试

```bash
moon check --target native && moon test --target native
graft_cli check --target native && graft_cli test --target native
```

## 许可证

Apache-2.0，详见 [`LICENSE`](LICENSE)。
