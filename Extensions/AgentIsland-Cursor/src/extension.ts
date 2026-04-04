import * as vscode from "vscode";

export function activate(context: vscode.ExtensionContext) {
  // Register URI handler for cursor://agentisland/jumpToTerminal?pid=X&tty=Y
  const uriHandler: vscode.UriHandler = {
    handleUri(uri: vscode.Uri) {
      if (uri.path === "/jumpToTerminal") {
        const params = new URLSearchParams(uri.query);
        const pid = params.get("pid");
        const tty = params.get("tty");
        jumpToTerminal(pid, tty);
      }
    },
  };

  context.subscriptions.push(vscode.window.registerUriHandler(uriHandler));

  // Register the command for manual invocation
  const cmd = vscode.commands.registerCommand(
    "agentisland.jumpToTerminal",
    () => {
      // When invoked manually, just focus the first terminal
      jumpToTerminal(null, null);
    }
  );
  context.subscriptions.push(cmd);
}

function jumpToTerminal(pid: string | null, tty: string | null): void {
  const terminals = vscode.window.terminals;

  if (terminals.length === 0) {
    // No terminals open; create one
    const term = vscode.window.createTerminal("AgentIsland");
    term.show(false);
    return;
  }

  // Try to find a matching terminal by PID or TTY name
  if (pid || tty) {
    for (const terminal of terminals) {
      // VS Code doesn't directly expose PID on the terminal object in all
      // versions, but processId is available as a Thenable.
      // For now, try matching by terminal name containing the tty or pid.
      const name = terminal.name.toLowerCase();
      if (tty && name.includes(tty.toLowerCase())) {
        terminal.show(false);
        return;
      }
    }

    // If PID match is needed, try using processId (async)
    if (pid) {
      matchTerminalByPid(terminals, parseInt(pid, 10));
      return;
    }
  }

  // Fallback: show the most recent terminal
  const lastTerminal = terminals[terminals.length - 1];
  lastTerminal.show(false);
}

async function matchTerminalByPid(
  terminals: readonly vscode.Terminal[],
  targetPid: number
): Promise<void> {
  for (const terminal of terminals) {
    try {
      const termPid = await terminal.processId;
      if (termPid === targetPid) {
        terminal.show(false);
        return;
      }
    } catch {
      // processId not available for this terminal
    }
  }

  // No match found; show the last terminal
  if (terminals.length > 0) {
    terminals[terminals.length - 1].show(false);
  }
}

export function deactivate() {
  // Nothing to clean up
}
