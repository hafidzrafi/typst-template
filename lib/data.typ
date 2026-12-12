// Shared YAML loader for event entrypoints. Paths are normalized to project
// root so `yaml()` resolves identically from `lib/` and from root entrypoints.

#let normalize-root-path(path) = {
  let clean = str(path).trim().replace("\\", "/")
  if clean == "" {
    panic("path must not be empty")
  }
  while clean.starts-with("./") {
    clean = clean.slice(2)
  }
  if clean.starts-with("/") { clean } else { "/" + clean }
}

#let parent-dir(path) = {
  let clean = normalize-root-path(path)
  let parts = clean.split("/")
  if parts.len() <= 2 { "" } else { parts.slice(0, -1).join("/") }
}

#let load-event-data(filename) = {
  let pointer = yaml("/events/aktif.yaml")
  if (
    type(pointer) != dictionary
    or "event" not in pointer
    or pointer.event == none
    or str(pointer.event).trim() == ""
  ) {
    panic("events/aktif.yaml must define a non-empty `event` slug")
  }
  let default-path = "events/" + str(pointer.event).trim() + "/" + filename
  let data-path = normalize-root-path(sys.inputs.at("data", default: default-path))
  let data = yaml(data-path)
  let event = if filename == "proposal.yaml" {
    data
  } else {
    let dir = parent-dir(data-path)
    yaml(dir + "/proposal.yaml")
  }
  (path: data-path, data: data, event: event)
}
