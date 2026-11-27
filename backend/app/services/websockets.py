from collections import defaultdict

from fastapi import WebSocket


class ConversationSockets:
    def __init__(self):
        self.connections: dict[int, set[WebSocket]] = defaultdict(set)

    async def connect(self, conversation_id: int, websocket: WebSocket) -> None:
        await websocket.accept()
        self.connections[conversation_id].add(websocket)

    def disconnect(self, conversation_id: int, websocket: WebSocket) -> None:
        self.connections[conversation_id].discard(websocket)
        if not self.connections[conversation_id]:
            self.connections.pop(conversation_id, None)

    async def broadcast(self, conversation_id: int, message: dict) -> None:
        stale = []
        for socket in list(self.connections[conversation_id]):
            try:
                await socket.send_json(message)
            except Exception:
                stale.append(socket)
        for socket in stale:
            self.disconnect(conversation_id, socket)


conversation_sockets = ConversationSockets()
