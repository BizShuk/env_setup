# VS Code

### settings.json

    keybindings.json settings.json snippets
    Windows:
        %APPDATA%\Code\User\settings.json
    macOS:
        $HOME/Library/Application Support/Code/User/settings.json
        $HOME/Library/Application Support/Code/User/settings.json
    Linux:
        $HOME/.config/Code/User/settings.json

### Extensions

To dump installed extensions:

    env_setup dump vscode-extension

To install extensions from `extensions.txt`:

    xargs -L 1 code --install-extension < config/vscode/vscode_extension_list.txt
