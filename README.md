# Tree

Tree 是一个使用 NASM 汇编实现的 x86-64 节点树语言原型。源程序使用 `.tree` 后缀。

## 构建和运行

需要 Linux x86-64、NASM、GCC/系统 C 运行库：

```sh
make
./build/Tree
make test
```

当前程序提供数值表达式 REPL（`+ - * /`、括号和一元正负号），每行计算一个表达式；EOF 或 `:quit` 退出。

## 语言设计初稿

节点模型、赋值、函数、switch、for 循环、return/break、项目启动及控制台的第一版语义提案见 [`docs/language-draft.md`](docs/language-draft.md)。它还不是当前解释器支持的语法。示例项目位于 `examples/`，是待讨论的语法样例，不能由现有 REPL 执行。

初稿采用的主要语法：

```tree
sum = ({ ~!~ a + b; }, a, b);
sum(2, 3)

(score) ?
  0: { "zero"; };
  : { "other"; };

(i = 0; i < 10; i = i + 1) { i; }
```

无英文关键字控制流程；`~!~` 返回，`!~` 退出最近一层循环。请根据初稿反馈缺失参数、switch 匹配/默认分支、节点地址、字符串转换以及项目参数映射的语义。
