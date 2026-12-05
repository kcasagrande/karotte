export type Id = string
export type Time = string

export interface DomainEvent {
    aggregateId: Id;
    eventId: Id;
    occurredAt: Time;
}

export type Wish =
    {
        title: string,
        artiste: string,
        for: string
    }