abstract class Shape {
    public abstract area() => int;
}
let s = Shape();
// EXPECT: error: Cannot create an instance of abstract class 'Shape'
