import {DomainEvent, Id, Time, Wish} from "./domain";
import { v4 as uuid } from 'uuid';

export class SessionOpenedEvent implements DomainEvent {
    constructor(
        public readonly eventId: Id,
        public readonly occurredAt: Time,
        public readonly aggregateId: Id,
        public readonly name: string
    ) {}
}

export class QueueRecomputedEvent implements DomainEvent {
    constructor(
        public readonly eventId: Id,
        public readonly occurredAt: Time,
        public readonly aggregateId: Id,
        public readonly queue: Wish[]
    )
}


export class OpenSessionCommand {
    constructor(
        public readonly name: string
    ) {}
}

export class ExpressWishCommand {
    constructor(
        public readonly sessionId: Id,
        public readonly wish: Wish
    ) {}
}

export type SessionCommand =
    | OpenSessionCommand
    | ExpressWishCommand

export class SessionCommandHandler {
    constructor(
        private readonly dependencies: SessionCommandHandler.Dependencies = {
            idGenerator: uuid,
            timeSupplier: () => new Date().toISOString()
        }
    ) {}

    handle(history: DomainEvent[] = [], command: SessionCommand): DomainEvent[] {
        return [];
    }

}

namespace SessionCommandHandler {
    export interface Dependencies {
        idGenerator: () => Id,
        timeSupplier: () => Time
    }
}