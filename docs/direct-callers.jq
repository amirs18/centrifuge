(.symbols[] | select(.module == $module and .name == $name)) as $callee
| [.graph.calls[] | select(.callee == $callee.id) | .caller] as $callers
| .symbols[]
| select(.id as $id | $callers | index($id))
| [.name, "\(.path):\(.span.start.line)"]
| @tsv
