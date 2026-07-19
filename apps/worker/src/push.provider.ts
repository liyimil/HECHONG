export interface PushMessage {
  recipientUserId: string;
  deviceIds: string[];
  title: string;
  body: string;
  data: Record<string, string | boolean>;
}

export abstract class PushProvider {
  abstract send(message: PushMessage): Promise<{ providerMessageId: string }>;
}
