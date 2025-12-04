public class ApprovisionnementsController:Controller{
    public ActionResult Index(){return View();}
    public ActionResult Details(int id){return View();}
    public ActionResult Create(){return View();}
    [HttpPost]
    public ActionResult Create(Approvisionnement approvisionnement){return RedirectToAction("Index");}
    public ActionResult Edit(int id){return View();}
    [HttpPost]
    public ActionResult Edit(Approvisionnement approvisionnement){return RedirectToAction("Index");}
    public ActionResult Delete(int id){return View();}
    [HttpPost, ActionName("Delete")]
    public ActionResult DeleteConfirmed(int id){return RedirectToAction("Index");}
}