export class DummyValueSupplier<Value> {
    private index;
    private readonly values: Value[];
    private readonly defaultValue: Value;

    constructor(values: Value[], defaultValue: Value) {
        this.index = 0;
        this.values = values.slice();
        this.defaultValue = defaultValue;
    }

    get(): Value {
        if (this.index >= this.values.length) {
            return this.defaultValue;
        } else {
            return this.values[this.index++];
        }
    }
}
