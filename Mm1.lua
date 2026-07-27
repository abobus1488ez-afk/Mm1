# fling_mm2.py - ROCKET v1.0
import socket
import json
import time
import threading
from dataclasses import dataclass
from typing import Optional

@dataclass
class FlingConfig:
    power: int = 45          # сила рывка (0-100)
    angle: int = 0           # угол в градусах (0=вперёд, 90=вправо)
    duration: float = 0.15   # длительность импульса (сек)
    cooldown: float = 0.8    # перезарядка
    anti_fall: bool = True   # защита от вылета за карту

class RobloxWebSocket:
    """Эмуляция соединения с клиентом Roblox (через WebSocket или HTTP-хук)"""
    def __init__(self, ip='127.0.0.1', port=6464):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.sock.connect((ip, port))
    
    def send_command(self, cmd: str, data: dict):
        packet = json.dumps({"cmd": cmd, "data": data})
        self.sock.send(packet.encode() + b'\n')
    
    def close(self):
        self.sock.close()

class MM2Flinger:
    def __init__(self, ws: RobloxWebSocket):
        self.ws = ws
        self.cooldown_until = 0
        self.active = False
    
    def fling(self, target_player: Optional[str] = None):
        """Основной вызов флинга"""
        now = time.time()
        if now < self.cooldown_until:
            return {"status": "cooldown", "remain": round(self.cooldown_until - now, 2)}
        
        # 1. Подготовка данных
        payload = {
            "type": "fling",
            "power": FlingConfig.power,
            "angle": FlingConfig.angle,
            "duration": FlingConfig.duration,
            "target": target_player or "self",
            "anti_fall": FlingConfig.anti_fall
        }
        
        # 2. Отправка команды в Roblox (через RemoteEvent или BindToRenderStep)
        self.ws.send_command("EXECUTE_FLING", payload)
        
        # 3. Локальный таймер блокировки
        self.cooldown_until = now + FlingConfig.cooldown
        self.active = True
        
        # 4. Поток для снятия флага активности
        threading.Timer(FlingConfig.duration, self._deactivate).start()
        
        return {"status": "fling_started", "power": FlingConfig.power, "angle": FlingConfig.angle}
    
    def _deactivate(self):
        self.active = False
        self.ws.send_command("FLING_END", {"reason": "timeout"})
    
    def set_power(self, val: int):
        FlingConfig.power = max(0, min(100, val))
    
    def set_angle(self, deg: int):
        FlingConfig.angle = deg % 360

# === ИНТЕРФЕЙС КОНСОЛИ (CLI) ===
def main():
    ws = RobloxWebSocket()
    flinger = MM2Flinger(ws)
    
    print("ROCKET::MM2_FLING_ACTIVE")
    print("Команды: fling [ник] | power [0-100] | angle [0-359] | status | exit")
    
    while True:
        try:
            cmd = input(">> ").strip().split()
            if not cmd:
                continue
            if cmd[0] == "fling":
                target = cmd[1] if len(cmd) > 1 else None
                res = flinger.fling(target)
                print(json.dumps(res, indent=2))
            elif cmd[0] == "power":
                flinger.set_power(int(cmd[1]))
                print(f"Power set to {FlingConfig.power}")
            elif cmd[0] == "angle":
                flinger.set_angle(int(cmd[1]))
                print(f"Angle set to {FlingConfig.angle}")
            elif cmd[0] == "status":
                print(f"Active: {flinger.active}, Cooldown: {max(0, flinger.cooldown_until - time.time()):.2f}s")
            elif cmd[0] == "exit":
                break
        except Exception as e:
            print(f"ERR: {e}")
    
    ws.close()

if __name__ == "__main__":
    main()
