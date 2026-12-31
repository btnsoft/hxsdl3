import sdl3.*;

/** Shows the two kinds of message boxes: a simple one, and one with its own buttons and colors. **/
class Main {
	static inline final CANCEL = 0;
	static inline final DONT_SAVE = 1;
	static inline final SAVE = 2;

	static function main() {
		SDL.SetAppMetadata("Example Message Box", "1.0", "com.example.dialogs-message-box");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		// Both functions wait until the box is closed. There is no window that they belong to here.
		SDL.ShowSimpleMessageBox(MessageBoxFlags.INFORMATION, "Simple message box", "This one only has an OK button.", null);

		final buttons = new MessageBoxButtonData(3);
		setButton(buttons.at(0), CANCEL, "Cancel", MessageBoxButtonFlags.ESCAPEKEY_DEFAULT);
		setButton(buttons.at(1), DONT_SAVE, "Don't save", 0);
		setButton(buttons.at(2), SAVE, "Save", MessageBoxButtonFlags.RETURNKEY_DEFAULT);

		// Systems with message boxes of their own (Windows, macOS) don't use the colors.
		final colors = new MessageBoxColorScheme();
		setColor(colors, BACKGROUND, 40, 44, 60);
		setColor(colors, TEXT, 235, 235, 235);
		setColor(colors, BUTTON_BORDER, 120, 130, 170);
		setColor(colors, BUTTON_BACKGROUND, 70, 80, 120);
		setColor(colors, BUTTON_SELECTED, 255, 170, 60);

		final data = new MessageBoxData();
		data.flags = MessageBoxFlags.WARNING;
		data.title = "Message box with buttons";
		data.message = "Do you want to save your changes?";
		data.numbuttons = 3;
		data.buttons = buttons;
		data.colorScheme = colors;

		final button = new Int32Ref();
		if (!SDL.ShowMessageBox(data, button))
			throw 'Couldn\'t show the message box: ${SDL.GetError()}';
		Sys.println(switch (button.value) {
			case SAVE: "Save";
			case DONT_SAVE: "Don't save";
			case CANCEL: "Cancel";
			case _: "The box was closed without a button.";
		});

		SDL.Quit();
	}

	static function setButton(button:MessageBoxButtonData, id:Int, text:String, flags:MessageBoxButtonFlags) {
		button.buttonID = id;
		button.text = text;
		button.flags = flags;
	}

	static function setColor(scheme:MessageBoxColorScheme, type:MessageBoxColorType, r:Int, g:Int, b:Int) {
		final color = scheme.colors.at(type);
		color.r = r;
		color.g = g;
		color.b = b;
	}
}
