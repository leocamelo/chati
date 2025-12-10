import chati/pubsub
import gleam/bit_array
import gleam/bytes_tree
import gleam/erlang/process
import gleam/http
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/otp/actor
import gleam/string_tree
import mist.{type Connection, type ResponseData}
import simplifile

pub fn main() -> Nil {
  let assert Ok(chat) = pubsub.start()

  let assert Ok(_) =
    fn(req: Request(Connection)) -> Response(ResponseData) {
      case req.method, req.path {
        http.Get, "/" -> {
          let assert Ok(html) = simplifile.read("priv/index.html")

          response.new(200)
          |> response.set_header("content-type", "text/html")
          |> response.set_body(mist.Bytes(bytes_tree.from_string(html)))
        }

        http.Get, "/sse" -> {
          mist.server_sent_events(
            req,
            response.new(200),
            init: fn(client) {
              actor.send(chat.data, pubsub.Subscribe(client))
              Ok(actor.initialised(client))
            },
            loop: fn(client, message, conn) {
              let event = message |> string_tree.from_string |> mist.event

              case mist.send_event(conn, event) {
                Ok(_) -> actor.continue(client)
                Error(_) -> {
                  actor.send(chat.data, pubsub.Unsubscribe(client))
                  actor.stop()
                }
              }
            },
          )
        }

        http.Post, "/messages" -> {
          let assert Ok(req) = mist.read_body(req, 1024)
          let assert Ok(message) = bit_array.to_string(req.body)

          actor.send(chat.data, pubsub.Publish(message))

          response.new(201)
          |> response.set_body(mist.Bytes(bytes_tree.new()))
        }

        _, _ -> {
          response.new(404)
          |> response.set_body(mist.Bytes(bytes_tree.new()))
        }
      }
    }
    |> mist.new
    |> mist.bind("localhost")
    |> mist.port(3000)
    |> mist.start

  process.sleep_forever()
}
