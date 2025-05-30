import 'package:json_annotation/json_annotation.dart';
part 'ticket.g.dart';

@JsonSerializable(genericArgumentFactories: true)
class Ticket {
  final int id;
  final int level; // 0->low, 1->middle, 2->high
  @JsonKey(name: 'reply_status')
  final int replyStatus; // 1->no, 0->reply
  final int status; // 1->close, 0->open
  final String subject;
  final List<TicketMessage>? message;
  @JsonKey(name: 'created_at')
  final int createdAt;
  @JsonKey(name: 'updated_at')
  final int updatedAt;
  @JsonKey(name: 'user_id')
  final int userId;

  Ticket({
    required this.id,
    required this.level,
    required this.replyStatus,
    required this.status,
    required this.subject,
    required this.message,
    required this.createdAt,
    required this.updatedAt,
    required this.userId,
  });

  factory Ticket.fromJson(Map<String, dynamic> json) => _$TicketFromJson(json);

  Map<String, dynamic> toJson() => _$TicketToJson(this);
}

@JsonSerializable(genericArgumentFactories: true)
class TicketMessage {
  final int id;
  @JsonKey(name: 'ticket_id')
  final int ticketId;
  @JsonKey(name: 'is_me')
  final bool isMe;
  final String message;
  @JsonKey(name: 'created_at')
  final int createdAt;
  @JsonKey(name: 'updated_at')
  final int updatedAt;

  TicketMessage({
    required this.id,
    required this.ticketId,
    required this.isMe,
    required this.message,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TicketMessage.fromJson(Map<String, dynamic> json) =>
      _$TicketMessageFromJson(json);

  Map<String, dynamic> toJson() => _$TicketMessageToJson(this);
}
