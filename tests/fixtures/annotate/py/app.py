from service import place_order

app = object()


@app.post("/orders")
def create(cart):
    return place_order(cart, "k")
