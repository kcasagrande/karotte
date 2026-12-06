import { expect } from 'chai';
import { v4 as uuid } from 'uuid';
import {
    SessionCommand,
    OpenSessionCommand,
    SessionOpenedEvent,
    SessionCommandHandler,
    ExpressWishCommand, QueueRecomputedEvent
} from '../src/session';
import {DomainEvent, Id} from "../src/domain";
import { DummyValueSupplier} from "./dummy-value-supplier";

describe('Session', () => {
    it('should create an empty queue when opened', () => {
        // GIVEN
        const sessionId = uuid();
        const sessionOpenedEventId = uuid();
        const idGenerator = new DummyValueSupplier<Id>([sessionId, sessionOpenedEventId], uuid());
        const history: DomainEvent[] = [];

        // WHEN
        const name = "Soirée Karaoké";
        const command: SessionCommand = new OpenSessionCommand(name);

        // THEN
        const sessionOpenedEventOccurredAt = '2026-12-05T12:00:00.000Z';
        const expectedEvents = [ new SessionOpenedEvent(sessionOpenedEventId, sessionOpenedEventOccurredAt, sessionId, name) ];
        const sut = new SessionCommandHandler({
            idGenerator: () => idGenerator.get(),
            timeSupplier: () => sessionOpenedEventOccurredAt
        });
        expect(sut.handle(history, command)).to.deep.equal(expectedEvents);
    });

    it('should append a wish to the queue when it\'s empty', () => {
        // GIVEN the session has just been opened
        const sessionId = uuid();
        const sessionOpenedEventId = uuid();
        const sessionOpenedEventOccurredAt = '2026-12-05T12:00:00.000Z';
        const name = "Soirée Karaoké";

        const history: DomainEvent[] = [
            new SessionOpenedEvent(sessionOpenedEventId, sessionOpenedEventOccurredAt, sessionId, name)
        ];

        // WHEN a wish is expressed
        const wish = {
            title: "Les démons de minuit",
            artiste: "Émile et Images",
            for: "Orion"
        };
        const command: SessionCommand = new ExpressWishCommand(sessionId, wish);

        // THEN the wish is appended to the queue
        const queueRecomputedEventId = uuid();
        const queueRecomputedEventOccurredAt = '2026-12-05T12:01:00.000Z';
        const expectedEvents = [
            new QueueRecomputedEvent(queueRecomputedEventId, queueRecomputedEventOccurredAt, sessionId, [wish])
        ];
        const sut = new SessionCommandHandler({
            idGenerator: () => queueRecomputedEventId,
            timeSupplier: () => queueRecomputedEventOccurredAt
        });
        expect(sut.handle(history, command)).to.deep.equal(expectedEvents);
    });
});