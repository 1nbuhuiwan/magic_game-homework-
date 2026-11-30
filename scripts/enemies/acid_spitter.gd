extends "res://scripts/enemies/goblin.gd"
## 喷酸怪（海洋维度）。
##
## 骨架复用哥布林那套"保持距离 + 扔东西"，区别只有两处：
##   1. 场景里换成了酸液弹（scenes/enemies/acid_flask.tscn），命中后把玩家的酸碱度往酸侧推；
##   2. 数值更肉更慢一点（见 acid_spitter.tscn）。
## 它存在的目的是让鲨鱼娘**不能一直站着输出**：被喷久了就过酸掉血，得用 Q 把 pH 拉回来。
