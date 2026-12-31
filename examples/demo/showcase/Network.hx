import haxe.io.Bytes;
import sdl3.*;
import sdl3.net.*;

/** A server and a client in the same program, only reachable from this computer. What you say goes to the server and back. **/
class Network {
	static inline final PORT = 48640;

	/** Packets that arrived. **/
	public var packets(default, null) = 0;

	final server:Server;
	final client:StreamSocket;
	final connections:Array<StreamSocket> = [];
	final here:Address;
	final sender:DatagramSocket;
	final receiver:DatagramSocket;
	final accepted = new PtrRef();
	final buffer = Bytes.alloc(1024);
	final said:String->Void;

	public function new(said:String->Void) {
		this.said = said;
		if (!NET.Init()) throw 'SDL_net: ${SDL.GetError()}';
		here = NET.ResolveHostname("127.0.0.1");
		Checks.set("addresses", NET.WaitUntilResolved(here, 5000) == Status.SUCCESS, NET.GetAddressString(here));
		var port = PORT, found:Server = null;
		while (found == null && port < PORT + 20) // another program may use the first ones
			found = NET.CreateServer(here, port++, 0);
		if (found == null) throw 'server: ${SDL.GetError()}';
		server = found;
		client = NET.CreateClient(here, port - 1, 0);
		receiver = NET.CreateDatagramSocket(here, port - 1, 0);
		sender = NET.CreateDatagramSocket(here, 0, 0);
		if (client == null || NET.WaitUntilConnected(client, 5000) != Status.SUCCESS || receiver == null || sender == null) throw 'sockets: ${SDL.GetError()}';
		this.port = port - 1;
	}

	final port:Int;

	public function say(text:String) {
		final bytes = Bytes.ofString(text);
		NET.WriteToStreamSocket(client, bytes, bytes.length);
	}

	/** Sends a packet that nobody answers. **/
	public function send(text:String) {
		final bytes = Bytes.ofString(text);
		NET.SendDatagram(sender, here, port, bytes, bytes.length);
	}

	public function update() {
		while (NET.AcceptClient(server, accepted) && accepted.value != null) connections.push(new StreamSocket(accepted.value));
		for (connection in connections) {
			final length = NET.ReadFromStreamSocket(connection, buffer, buffer.length);
			if (length > 0) NET.WriteToStreamSocket(connection, buffer, length);
		}
		final length = NET.ReadFromStreamSocket(client, buffer, buffer.length);
		if (length > 0) {
			Checks.set("TCP", true);
			said(buffer.getString(0, length));
		}
		while (NET.ReceiveDatagram(receiver, accepted) && accepted.value != null) {
			final datagram = Mem.wrap(new Datagram(0), accepted.value);
			if (datagram.buf.toBytes(datagram.buflen).toString() == "tick") packets++;
			NET.DestroyDatagram(datagram);
			Checks.set("UDP", packets > 0);
		}
	}

	public function destroy() {
		for (socket in connections.concat([client])) NET.DestroyStreamSocket(socket);
		NET.DestroyServer(server);
		NET.DestroyDatagramSocket(sender);
		NET.DestroyDatagramSocket(receiver);
		NET.UnrefAddress(here);
		NET.Quit();
	}
}
