import gleam/erlang/process.{type Subject}
import gleam/io
import gleam/otp/actor
import gleam/set.{type Set}

pub type Message {
  Subscribe(client: Subject(String))
  Unsubscribe(client: Subject(String))
  Publish(message: String)
}

pub fn start() {
  actor.new(set.new())
  |> actor.on_message(handle_message)
  |> actor.start
}

fn handle_message(clients: Set(Subject(String)), message: Message) {
  case message {
    Subscribe(client) -> {
      io.println("Client connected")
      actor.continue(set.insert(clients, client))
    }
    Unsubscribe(client) -> {
      io.println("Client disconnected")
      actor.continue(set.delete(clients, client))
    }
    Publish(message) -> {
      io.println("Message " <> message)
      set.each(clients, actor.send(_, message))
      actor.continue(clients)
    }
  }
}
