abstract class Shape {
    public abstract area() => int;
}
let p = new Shape();
// EXPECT: error: Cannot create an instance of abstract class 'Shape'
