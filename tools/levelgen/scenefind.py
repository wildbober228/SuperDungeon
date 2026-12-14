"""Поиск узлов сцены по родителю, началу имени и позиции (по тексту .tscn)."""
import re


class SceneIndex:
    def __init__(self, path):
        txt = open(path, encoding="utf-8").read()
        self.nodes = {}
        for m in re.finditer(r'\[node name="([^"]+)" type="[^"]+" parent="([^"]+)"[^\]]*\]\n(?:transform = Transform3D\(([^)]*)\))?', txt):
            n, parent, t = m.groups()
            pos = tuple(round(float(x), 3) for x in t.split(",")[9:12]) if t else (0.0, 0.0, 0.0)
            path_ = n if parent == "." else f"{parent}/{n}"
            self.nodes[path_] = pos

    def find(self, parent, prefix, pos, tol=0.05):
        hits = [p for p, q in self.nodes.items()
                if p.startswith(parent + "/" + prefix) and p.count("/") == parent.count("/") + 1
                and all(abs(a - c) < tol for a, c in zip(q, pos))]
        if len(hits) != 1:
            raise KeyError((parent, prefix, pos, hits))
        return hits[0]
