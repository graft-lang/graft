# Graft

[English](README.md) | 简体中文

面向 [MoonBit](https://www.moonbitlang.com/) 的语言扩展，编译输出普通 `.mbt`。

- [简介](#简介)
- [示例](#示例)
- [特性](#特性)
- [快速开始](#快速开始)
- [从源码构建](#从源码构建)
- [相关仓库](#相关仓库)
- [许可证](#许可证)

## 简介

Graft（`.gmbt`）在 MoonBit 上扩展了类型级编程、高阶 trait、作用域隐式参数与 elaborator 宏，同时与现有的 MoonBit 代码和工具链保持兼容。

每个 `.gmbt` 文件都会在交给 `moonc` 之前编译成普通 `.mbt`。同一个包里的 `.mbt` 文件不受影响，优化与多后端代码生成（`native`、`wasm-gc`、`js`）继续由 `moonc` 负责；用 Graft 写的库发布后也能直接被普通 MoonBit 项目引入，不需要任何 Graft 运行时。

Graft 本身用 `.gmbt` 自举。目前还处于早期开发阶段，语法和编译器 API 随时可能调整。

## 示例

**声明式 UI / Builder DSL**（上下文函数 + 尾随块，无需宏）

```gmbt
pub fn vstack(
  spacing~ : Int = 0,
  body : () using (Composer) -> Unit,
) using (c : Composer) -> Unit { ... }

pub fn dashboard(items : Array[String]) -> Ui {
  render {
    vstack(spacing=8) {
      card("Inbox") {
        for_each(items) { item =>
          text(item)
        }
      }
      button("Refresh") { reload() }
    }
  }
}
```

**标签字符串宏**（在代码里嵌入 SQL、路由等 DSL）

```gmbt
// 编译期解析、校验并推导类型
let user = @sql.query$"SELECT id, name FROM users WHERE id = \{uid}"
println("\{user.id}: \{user.name}")

let ep = @http.route$"/users/\{id}/posts/\{slug}"
```

**类型级编程**（Match Types、具名元组与多行 `#|` 类型字面量）

```gmbt
// 幂等 SQL LEFT JOIN 行投影（不会把 Option[T] 套两层）
pub type Nullable[T] = match T {
  Option[U] => Option[U]
  Other => Option[Other]
}
pub type LeftJoin[L : NamedTuple, R : NamedTuple] =
  @tuple.Concat[L, @tuple.Map[R, Nullable]]

// 在类型检查器里直接跑 Lisp 解释器
let out = @tuple.label_name[
  RunLisp[
    #|((lambda (x y) (cons y (cons x (quote ()))))
    #| (quote first) (quote second))
  ],
]() // 编译后直接降级为普通 MoonBit 常量："(second first)"
```

更多示例见 [`examples/`](examples/)。

## 特性

**类型系统**
- Match Types（编译期类型计算）
- 关联类型、GAT 与高阶类型 trait（`where Self[_]`）
- 位置元组、`#(...)` 具名元组、编译期行操作以及结构体投影（`FromStruct`）
- 编译期特化与单态化

**语法与 DSL**
- 块级 `using` / `given` 隐式参数与上下文函数类型
- 尾随闭包块语法（trailing blocks）

**Elaboration 与宏系统**
- 用普通 MoonBit 编写类型感知的 elaborator（[`std/elab`](std/elab/)），支持声明宏、函数体宏、表达式宏与标签字符串宏（`#@pkg.attr`、`@pkg.macro!`、`@pkg.tag$"..."`）
- 在进程内虚拟机中执行，支持类型与 ADT 查询、多轮延迟展开以及 `@graft.quote!` 卫生代码生成
- 支持 IDE elaborator（`ide_elab`），为自定义宏提供 LSP 补全、悬停、跳转定义和语义高亮

**工具链**
- `graft_cli` CLI 封装 `moon` 工作流（`check`、`test`、`fmt`、`run`、`publish` 等）
- 增量语言服务器（`graft_cli lsp`），支持源码映射诊断、悬停、跳转定义、内联提示、重命名和格式化
- [`editors/`](editors/) 提供 VS Code、Neovim 和 Helix 配置

## 快速开始

从 Mooncakes 安装 CLI（会在 `~/.moon/bin` 下安装 `graft_cli` 可执行文件）：

```bash
moon install graft-lang/graft_cli
# 可选：创建简短的 `graft` 软链接
ln -sf ~/.moon/bin/graft_cli ~/.moon/bin/graft
```

```bash
graft_cli new --lib my_lib
cd my_lib
graft_cli check --target native
graft_cli test --target native
```

## 从源码构建

Graft 使用 `.gmbt` 自举。全新环境下先安装已发布的 CLI，再运行自举脚本：

```bash
moon install graft-lang/graft_cli
moon run scripts/bootstrap.mbtx -- --test
```

## 相关仓库

- [`graft-lang/x`](https://github.com/graft-lang/x)：扩展库与宏

## 许可证

Apache-2.0，详见 [`LICENSE`](LICENSE)。
