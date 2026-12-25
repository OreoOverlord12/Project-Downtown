from cars import *; import build,sys
s=Scene(); s.density=8
s.floor(-22,-14,22,16,0,M('concrete')); s.solid((0,-.5,0),(44,1,30)); wall(s,(-22,-14),(22,-14),0,4,.2,M('stucco'),M('paint','d8cdb8'),[])
items=[lambda:car(s,'sedan','8a2f2b'),lambda:car(s,'hatch','2f6f8f'),lambda:car(s,'suv','3c4a42',seed=1),lambda:car(s,'pickup','c98a2e',seed=2),lambda:car(s,'sedan','f0b429',taxi=True)]
for i,f in enumerate(items):
    with s.at(-9+i*3.4,0,9,30): f()
with s.at(9.5,0,8,24): parcel_truck(s)
with s.at(15.5,0,6,10): bus(s)
row=[[booth_seat,lambda s:(diner_table(s),condiments(s,.3),plate(s,-.2,.765,.1,1),mug(s,.05,.765,-.2)),stool,jukebox,lambda s:(counter(s,1.8),register(s,1.05)),sofa,armchair,coffee_table,tv_stand,bookcase,floor_lamp,plant,bed,nightstand,dresser],[wardrobe,desk,office_chair,toilet,vanity,bathtub,lambda s:cabinet(s,1.2),stove,fridge,steel_table,grill,fryer,wire_shelf,washer,dryers,chair,cafe_chair],[gondola,cooler,produce,checkout,lambda s:(counter(s,1.4),espresso(s,1.03)),pastry_case,arcade_cab,vending,record_bin,workbench,bike,boxes,crate,pallet],[street_lamp,hydrant,mailbox,trash_can,bench,lambda s:tree(s,5.5,1.6),lambda s:bush(s),lambda s:hedge(s,2),planter,meter,news_box,dumpster,ac_unit,stop_sign,umbrella_table,bbq,street_names,lambda s:picket(s,1.6),lambda s:fence(s,1.6)]]
for r,fs in enumerate(row):
    x=-20
    for f in fs:
        t=Scene(); f(t); p=np.concatenate([q for ch in t.chunks.values() for b in ch.values() for q in b.p]); w=np.ptp(p[:,0])
        x+=w/2
        with s.at(x-(p[:,0].max()+p[:,0].min())/2,0,-11.6+r*4.2): f(s)
        x+=w/2+.45
build.build(s,'showroom',2048,1024,spp=100)
