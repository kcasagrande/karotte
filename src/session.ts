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
    private queue: Wish[] = [];

    constructor(
        private readonly dependencies: SessionCommandHandler.Dependencies = {
            idGenerator: uuid,
            timeSupplier: () => new Date().toISOString()
        }
    ) {}

    handle(history: DomainEvent[] = [], command: SessionCommand): DomainEvent[] {
        const sessionId = history[0]?.aggregateId || this.dependencies.idGenerator();
        const currentTime = this.dependencies.timeSupplier();

        if (command instanceof OpenSessionCommand) {
            return [
                new SessionOpenedEvent(
                    this.dependencies.idGenerator(),
                    currentTime,
                    sessionId,
                    command.name
                )
            ];
        } else if (command instanceof ExpressWishCommand) {
            this.queue.push(command.wish);
            return [
                new QueueRecomputedEvent(
                    this.dependencies.idGenerator(),
                    currentTime,
                    sessionId,
                    this.queue
                )
            ];
        }

        return history;
    }

}

namespace SessionCommandHandler {
    export interface Dependencies {
        idGenerator: () => Id,
        timeSupplier: () => Time
    }
}