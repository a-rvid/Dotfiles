--!nonstrict

function render()
  panel.render(ui.column({ gap = 10, align = "stretch" }, {
    ui.label({ text = "Sign in securely in a terminal. Configure a custom server with bw config server first." }),
    ui.row({ gap = 8, align = "center" }, {
      ui.button({ text = "Open terminal", variant = "primary", onClick = "onLogin" }),
      ui.button({ text = noctalia.tr("panel.close"), variant = "ghost", onClick = "onClosePanel" }),
    }),
  }))
end

function onLogin()
  panel.close()
  noctalia.state.set("command", { action = "login" })
end

function onClosePanel()
  panel.close()
end

function onOpen(_context)
  render()
end
