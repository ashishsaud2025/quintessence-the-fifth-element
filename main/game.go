components {
  id: "script"
  component: "/main/game.script"
}
embedded_components {
  id: "visual_factory"
  type: "factory"
  data: "prototype: \"/main/visual.go\"\n"
  ""
}
embedded_components {
  id: "fx_factory"
  type: "factory"
  data: "prototype: \"/main/fx.go\"\n"
  ""
}
