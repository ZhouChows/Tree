# Tree

Tree 是 Linux x86-64/NASM 汇编编写的节点树语言实验原型。语言源文件使用 `.tree` 后缀。仓库名应为 `Tree`；若 GitHub 尚未重命名仓库，仓库地址目前仍可能显示为 `ZhouChows/D-Base`。

## 项目引导原型

程序以可执行文件 basename 作为项目名，并在当前工作目录查找/创建 `<项目名>.treeproj.json`。配置格式：

```json
{
  "ProjectStart": "",
  "MainArguments": []
}
```

`ProjectStart` 为空或缺省时表示 `Root.tree.Main`。`MainArguments` 缺省时默认为空数组。程序查找/创建 `Root.tree`，默认内容为：

```tree
Main=({},);
```

构建和运行：

```sh
make
./build/Tree
make test
```

原型会发现或初始化项目配置与根文件、读取入口配置、保留 MainArguments 的 JSON 数组文本，并验证根文件中有 `Main=`。当前只接受默认入口或显式 `Root.tree.Main`。

## 实现范围与限制

目前这是启动协议骨架，不是完整解释器：JSON 读取是轻量原型（仅支持简单字符串入口和无嵌套数组的 MainArguments 文本），`MainArguments` 尚未绑定为参数节点；`Root.tree` 仅做 `Main=` 标记检查，函数体未解析或执行；`ProjectStart` 尚不支持任意文件/节点路径。节点树实例化、赋值引用语义、点号访问、函数调用和数值求值需后续实现。

所有运行时代码使用 NASM 汇编并存放于 `.tree` 文件中，C 库只提供 Linux 文件与启动 ABI。
