def keep(src):
    out=[]
    for z in src:
        if z["id"] == "probe-hide":
            continue
        out.append(z)
    return out
