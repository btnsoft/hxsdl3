import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import sdl3.*;
import sdl3.net.*;

/**
	A server that sends back what it gets, and a client that talks to it, both in this program and only on this
	computer. Nothing in SDL_net waits unless you ask it to, so one loop can take care of all sockets.
**/
class Main {
	static inline final PORT = 48621;

	static function main() {
		SDL.SetAppMetadata("Example Net Echo", "1.0", "com.example.net-echo");
		if (!NET.Init())
			throw 'Couldn\'t initialize SDL_net: ${SDL.GetError()}';

		// Names are looked up in the background. This one is quick, so just wait for it.
		final address = NET.ResolveHostname("127.0.0.1");
		if (NET.WaitUntilResolved(address, -1) != Status.SUCCESS)
			throw 'Couldn\'t resolve the address: ${SDL.GetError()}';

		// With `null` instead of an address, other computers could connect, too.
		final server = NET.CreateServer(address, PORT, 0);
		if (server == null)
			throw 'Couldn\'t create the server: ${SDL.GetError()}';

		final client = NET.CreateClient(address, PORT, 0);
		if (client == null || NET.WaitUntilConnected(client, 5000) != Status.SUCCESS)
			throw 'Couldn\'t connect: ${SDL.GetError()}';
		NET.UnrefAddress(address);

		final messages = ["Hello!", "Is anybody there?", "Çok güzel."];
		final connections:Array<StreamSocket> = []; // the clients, as the server sees them
		final accepted = new PtrRef();
		final buffer = Bytes.alloc(512);
		var expected = 0; // bytes that the client is still waiting for
		var answer = new BytesBuffer();

		while (messages.length > 0 || expected > 0) {
			// The server: take new clients, and send back what the others have sent.
			while (NET.AcceptClient(server, accepted) && accepted.value != null) {
				final connection = new StreamSocket(accepted.value);
				Sys.println("server: a client has connected");
				connections.push(connection);
			}
			for (connection in connections.copy()) {
				final length = NET.ReadFromStreamSocket(connection, buffer, buffer.length);
				if (length > 0) {
					NET.WriteToStreamSocket(connection, buffer, length);
				} else if (length < 0) { // the client is gone.
					NET.DestroyStreamSocket(connection);
					connections.remove(connection);
				}
			}

			// The client: say something, then wait for the whole answer. It can arrive in pieces.
			if (expected == 0) {
				final message = Bytes.ofString(messages.shift());
				Sys.println('client: $message');
				NET.WriteToStreamSocket(client, message, message.length);
				expected = message.length;
				answer = new BytesBuffer();
			}
			final length = NET.ReadFromStreamSocket(client, buffer, buffer.length);
			if (length < 0)
				throw 'The connection was lost: ${SDL.GetError()}';
			answer.addBytes(buffer, 0, length);
			expected -= length;
			if (length > 0 && expected == 0)
				Sys.println('answer: ${answer.getBytes()}');

			SDL.Delay(1);
		}

		NET.DestroyStreamSocket(client);
		for (connection in connections)
			NET.DestroyStreamSocket(connection);
		NET.DestroyServer(server);
		NET.Quit();
		SDL.Quit();
	}
}
