"""Генератор пакетов вызовов Redot MCP (для tools/mcp_call.py --batch)."""
import json
import math
import subprocess

PROJECT = "/home/wildbober/ForDanikProd"


class Batch:
    def __init__(self):
        self.calls = []

    def scene(self, path, root_type, root_name):
        self.calls.append(["scene_action", {"action": "create", "scene_path": path,
                                            "node_type": root_type, "node_name": root_name}])

    def add(self, scene, parent, ntype, name, **props):
        self.calls.append(["scene_action", {"action": "add", "scene_path": scene, "node_path": parent,
                                            "node_type": ntype, "node_name": name}])
        path = name if parent == "." else f"{parent}/{name}"
        self.props(scene, path, **props)
        return path

    def inst(self, scene, parent, src, name, **props):
        self.calls.append(["scene_action", {"action": "instance", "scene_path": scene, "node_path": parent,
                                            "instance_path": src, "node_name": name}])
        path = name if parent == "." else f"{parent}/{name}"
        self.props(scene, path, **props)
        return path

    def props(self, scene, path, **props):
        for key, value in props.items():
            if key in ("pos", "rot", "scl"):
                prop = {"pos": "position", "rot": "rotation", "scl": "scale"}[key]
                value = {"x": float(value[0]), "y": float(value[1]), "z": float(value[2])}
                # Нулевой вектор вместе с другими правками может не сохраниться — пропускаем его.
                if prop in ("position", "rotation") and all(abs(v) < 1e-9 for v in value.values()):
                    continue
            else:
                prop = key
            self.set(scene, path, prop, value)

    def set(self, scene, path, prop, value):
        if isinstance(value, tuple) and len(value) == 3:
            value = {"x": float(value[0]), "y": float(value[1]), "z": float(value[2])}
        self.calls.append(["scene_action", {"action": "set_prop", "scene_path": scene, "node_path": path,
                                            "property": prop, "value": value}])

    def connect(self, scene, path, signal, target, method):
        self.calls.append(["scene_action", {"action": "connect", "scene_path": scene, "node_path": path,
                                            "signal": signal, "target_node": target, "method": method}])

    def res(self, path, rtype, **props):
        self.calls.append(["resource_action", {"action": "create", "path": path, "type": rtype}])
        for key, value in props.items():
            self.mod(path, key, value)

    def mod(self, path, prop, value):
        if isinstance(value, tuple) and len(value) == 3:
            value = {"x": float(value[0]), "y": float(value[1]), "z": float(value[2])}
        elif isinstance(value, tuple) and len(value) == 2:
            value = {"x": float(value[0]), "y": float(value[1])}
        self.calls.append(["resource_action", {"action": "modify", "path": path, "property": prop, "value": value}])

    def save(self, file):
        with open(file, "w", encoding="utf-8") as f:
            json.dump(self.calls, f, ensure_ascii=False, indent=0)
        return len(self.calls)

    def run(self, file, mode="--batch"):
        import os
        file = os.path.abspath(file)
        n = self.save(file)
        print(f"{n} вызовов → {file}")
        r = subprocess.run(["python3", "tools/mcp_call.py", mode, file], cwd=PROJECT,
                           capture_output=True, text=True)
        out = r.stdout + r.stderr
        errors = [l for l in out.splitlines() if "rror" in l or "ailed" in l]
        print(out[-1500:] if errors else out[-400:])
        return r.returncode


def deg(a):
    return math.radians(a)
